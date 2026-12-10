// Montex DOOM — sound and music modules for doomgeneric.
// SFX: DMX lumps (8-bit unsigned PCM) mixed on 16 channels with resampling and stereo separation.
// Music: Standard MIDI Files (Freedoom ships MIDI lumps) played by a built-in
// General MIDI software synthesizer (simple waveform instruments + synthesized drums).

#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "doomtype.h"
#include "i_sound.h"
#include "w_wad.h"
#include "z_zone.h"
#include "m_misc.h"
#include "deh_str.h"
#include "montex_engine.h"

// Config variables bound by i_sound.c (libsamplerate is not used; the mixer resamples itself).
int use_libsamplerate = 0;
float libsamplerate_scale = 0.65f;

static pthread_mutex_t g_audioLock = PTHREAD_MUTEX_INITIALIZER;

// =====================================================================
// SFX
// =====================================================================

#define NUM_CHANNELS 16

typedef struct { const uint8_t *samples; uint32_t count; uint32_t rate; } sfxdata_t;
typedef struct { const sfxdata_t *sfx; uint64_t pos; float gainL, gainR; int active; } channel_t;

static channel_t g_channels[NUM_CHANNELS];
static boolean g_usePrefix;
static boolean g_soundReady;

static snddevice_t g_sfxDevices[] = {
    SNDDEVICE_SB, SNDDEVICE_PAS, SNDDEVICE_GUS, SNDDEVICE_WAVEBLASTER,
    SNDDEVICE_SOUNDCANVAS, SNDDEVICE_AWE32,
};

static void LumpName(sfxinfo_t *sfx, char *buf, size_t len)
{
    if (sfx->link != NULL) sfx = sfx->link;
    if (g_usePrefix) M_snprintf(buf, len, "ds%s", DEH_String(sfx->name));
    else M_StringCopy(buf, DEH_String(sfx->name), len);
}

// Decodes a DMX sound lump (format 3) once and caches it in sfx->driver_data.
static const sfxdata_t *LoadSfx(sfxinfo_t *sfx)
{
    if (sfx->driver_data) return sfx->driver_data;
    char name[9];
    LumpName(sfx, name, sizeof(name));
    int lump = W_CheckNumForName(name);
    if (lump < 0) return NULL;
    int len = W_LumpLength(lump);
    const uint8_t *d = W_CacheLumpNum(lump, PU_STATIC);
    if (len < 8 || d[0] != 3 || d[1] != 0)
    {
        fprintf(stderr, "Montex: %s is not a DMX sound lump\n", name);
        return NULL;
    }
    uint32_t rate = d[2] | (d[3] << 8);
    uint32_t length = d[4] | (d[5] << 8) | (d[6] << 16) | ((uint32_t)d[7] << 24);
    if (length > (uint32_t)len - 8) length = (uint32_t)len - 8;
    sfxdata_t *s = Z_Malloc(sizeof(sfxdata_t), PU_STATIC, NULL);
    // DMX pads 16 bytes before and after the samples.
    if (length > 32) { s->samples = d + 8 + 16; s->count = length - 32; }
    else { s->samples = d + 8; s->count = length; }
    s->rate = rate ? rate : 11025;
    sfx->driver_data = s;
    return s;
}

static boolean SFX_Init(boolean use_sfx_prefix)
{
    g_usePrefix = use_sfx_prefix;
    memset(g_channels, 0, sizeof(g_channels));
    g_soundReady = true;
    printf("Montex: SFX mixer ready (%d channels)\n", NUM_CHANNELS);
    return true;
}

static void SFX_Shutdown(void)
{
    pthread_mutex_lock(&g_audioLock);
    memset(g_channels, 0, sizeof(g_channels));
    g_soundReady = false;
    pthread_mutex_unlock(&g_audioLock);
}

static int SFX_GetLumpNum(sfxinfo_t *sfx)
{
    char name[9];
    LumpName(sfx, name, sizeof(name));
    return W_GetNumForName(name);
}

static void SFX_Update(void)
{
    // Free channels whose sample finished playing.
    pthread_mutex_lock(&g_audioLock);
    for (int i = 0; i < NUM_CHANNELS; i++)
        if (g_channels[i].active && g_channels[i].sfx &&
            (g_channels[i].pos >> 16) >= g_channels[i].sfx->count)
            g_channels[i].active = 0;
    pthread_mutex_unlock(&g_audioLock);
}

static void ComputeGains(channel_t *c, int vol, int sep)
{
    float v = vol / 127.0f;
    float l = (254 - sep) / 127.0f, r = sep / 127.0f;
    l = l > 1 ? 1 : (l < 0 ? 0 : l);
    r = r > 1 ? 1 : (r < 0 ? 0 : r);
    c->gainL = v * l; c->gainR = v * r;
}

static void SFX_UpdateParams(int ch, int vol, int sep)
{
    if (ch < 0 || ch >= NUM_CHANNELS) return;
    pthread_mutex_lock(&g_audioLock);
    ComputeGains(&g_channels[ch], vol, sep);
    pthread_mutex_unlock(&g_audioLock);
}

static int SFX_Start(sfxinfo_t *sfxinfo, int ch, int vol, int sep)
{
    if (ch < 0 || ch >= NUM_CHANNELS) return -1;
    const sfxdata_t *s = LoadSfx(sfxinfo);
    if (!s) return -1;
    pthread_mutex_lock(&g_audioLock);
    channel_t *c = &g_channels[ch];
    c->sfx = s; c->pos = 0; c->active = 1;
    ComputeGains(c, vol, sep);
    pthread_mutex_unlock(&g_audioLock);
    return ch;
}

static void SFX_Stop(int ch)
{
    if (ch < 0 || ch >= NUM_CHANNELS) return;
    pthread_mutex_lock(&g_audioLock);
    g_channels[ch].active = 0;
    pthread_mutex_unlock(&g_audioLock);
}

static boolean SFX_IsPlaying(int ch)
{
    if (ch < 0 || ch >= NUM_CHANNELS) return false;
    pthread_mutex_lock(&g_audioLock);
    boolean r = g_channels[ch].active;
    pthread_mutex_unlock(&g_audioLock);
    return r;
}

static void SFX_Cache(sfxinfo_t *sounds, int num)
{
    int ok = 0;
    for (int i = 0; i < num; i++)
        if (sounds[i].name[0] && LoadSfx(&sounds[i])) ok++;
    printf("Montex: cached %d sound effects\n", ok);
}

sound_module_t DG_sound_module = {
    g_sfxDevices, (int)(sizeof(g_sfxDevices) / sizeof(g_sfxDevices[0])),
    SFX_Init, SFX_Shutdown, SFX_GetLumpNum, SFX_Update, SFX_UpdateParams,
    SFX_Start, SFX_Stop, SFX_IsPlaying, SFX_Cache,
};

// =====================================================================
// MIDI music
// =====================================================================

typedef struct { double time; uint8_t status, d1, d2; } midievent_t;
typedef struct { midievent_t *ev; int count; double length; } song_t;

typedef struct { uint32_t tick; uint32_t order; uint8_t status, d1, d2; uint32_t tempo; } rawevent_t;

static uint32_t ReadVLQ(const uint8_t **p, const uint8_t *end)
{
    uint32_t v = 0;
    while (*p < end) { uint8_t b = *(*p)++; v = (v << 7) | (b & 0x7f); if (!(b & 0x80)) break; }
    return v;
}

static int CompareRaw(const void *a, const void *b)
{
    const rawevent_t *x = a, *y = b;
    if (x->tick != y->tick) return x->tick < y->tick ? -1 : 1;
    return x->order < y->order ? -1 : (x->order > y->order);
}

static song_t *ParseMidi(const uint8_t *d, int len)
{
    if (len < 14 || memcmp(d, "MThd", 4) != 0) return NULL;
    int ntracks = (d[10] << 8) | d[11];
    int division = (d[12] << 8) | d[13];
    if (division & 0x8000 || division == 0) division = 96;
    const uint8_t *p = d + 8 + ((d[4] << 24) | (d[5] << 16) | (d[6] << 8) | d[7]);
    const uint8_t *end = d + len;

    int cap = 4096, n = 0;
    rawevent_t *raw = malloc(cap * sizeof(rawevent_t));
    uint32_t order = 0;
    for (int t = 0; t < ntracks && p + 8 <= end; t++)
    {
        uint32_t tlen = (p[4] << 24) | (p[5] << 16) | (p[6] << 8) | p[7];
        if (memcmp(p, "MTrk", 4) != 0) { p += 8 + tlen; continue; }
        const uint8_t *q = p + 8, *tend = p + 8 + tlen;
        if (tend > end) tend = end;
        uint32_t tick = 0; uint8_t running = 0;
        while (q < tend)
        {
            tick += ReadVLQ(&q, tend);
            if (q >= tend) break;
            uint8_t st = *q;
            if (st & 0x80) q++; else st = running;
            if (n + 1 >= cap) { cap *= 2; raw = realloc(raw, cap * sizeof(rawevent_t)); }
            rawevent_t *e = &raw[n];
            memset(e, 0, sizeof(*e));
            e->tick = tick; e->order = order++;
            if (st == 0xff)
            {
                if (q >= tend) break;
                uint8_t type = *q++;
                uint32_t l = ReadVLQ(&q, tend);
                if (type == 0x51 && l == 3 && q + 3 <= tend)
                {
                    e->status = 0xff;
                    e->tempo = (q[0] << 16) | (q[1] << 8) | q[2];
                    n++;
                }
                q += l;
                if (type == 0x2f) break;
            }
            else if (st == 0xf0 || st == 0xf7)
            {
                q += ReadVLQ(&q, tend);
            }
            else if (st >= 0x80)
            {
                running = st;
                int two = (st & 0xf0) != 0xc0 && (st & 0xf0) != 0xd0;
                if (q + (two ? 2 : 1) > tend) break;
                e->status = st; e->d1 = q[0]; e->d2 = two ? q[1] : 0;
                q += two ? 2 : 1;
                n++;
            }
            else break; // corrupt data
        }
        p += 8 + tlen;
    }
    qsort(raw, n, sizeof(rawevent_t), CompareRaw);

    song_t *s = calloc(1, sizeof(song_t));
    s->ev = malloc((n ? n : 1) * sizeof(midievent_t));
    double time = 0, tempo = 500000.0;
    uint32_t lastTick = 0;
    for (int i = 0; i < n; i++)
    {
        time += (raw[i].tick - lastTick) * tempo / (division * 1e6);
        lastTick = raw[i].tick;
        if (raw[i].status == 0xff) { tempo = raw[i].tempo ? raw[i].tempo : 500000.0; continue; }
        midievent_t *e = &s->ev[s->count++];
        e->time = time; e->status = raw[i].status; e->d1 = raw[i].d1; e->d2 = raw[i].d2;
    }
    s->length = time + 0.5;
    free(raw);
    return s;
}

// ----- synthesizer -----

enum { W_SINE, W_TRI, W_SAW, W_SQUARE, W_DIST, W_DRUM };
#define NUM_VOICES 32

typedef struct {
    int active, channel, note, wave, releasing;
    float phase, freq, amp, env, attack, decay, sustain, release, pitchDrop, noiseMix;
    int stage;
    uint32_t noise;
} voice_t;

typedef struct { int program; float volume, expression, pan, bend; } midichan_t;

static voice_t g_voices[NUM_VOICES];
static midichan_t g_mchan[16];
static song_t *g_song;
static int g_songPos, g_looping, g_musicPlaying, g_musicPaused;
static double g_songTime;
static float g_musicVolume = 1.0f;

static void ResetChannels(void)
{
    for (int i = 0; i < 16; i++)
    {
        g_mchan[i].program = 0; g_mchan[i].volume = 100 / 127.0f;
        g_mchan[i].expression = 1.0f; g_mchan[i].pan = 0.5f; g_mchan[i].bend = 0;
    }
    memset(g_voices, 0, sizeof(g_voices));
}

static void NoteOn(int ch, int note, int vel)
{
    int slot = -1; float quietest = 2.0f;
    for (int i = 0; i < NUM_VOICES; i++)
    {
        if (!g_voices[i].active) { slot = i; break; }
        if (g_voices[i].env < quietest) { quietest = g_voices[i].env; slot = i; }
    }
    voice_t *v = &g_voices[slot];
    memset(v, 0, sizeof(*v));
    v->active = 1; v->channel = ch; v->note = note;
    v->amp = vel / 127.0f; v->noise = 0x12345u + (uint32_t)note * 977u;
    v->freq = 440.0f * powf(2.0f, (note - 69) / 12.0f);
    v->attack = 0.005f; v->decay = 0.3f; v->sustain = 0.7f; v->release = 0.15f;

    if (ch == 9) // General MIDI percussion
    {
        v->wave = W_DRUM; v->sustain = 0; v->release = 0.05f;
        if (note == 35 || note == 36) { v->freq = 110; v->pitchDrop = 0.93f; v->noiseMix = 0.1f; v->decay = 0.25f; }
        else if (note == 38 || note == 40) { v->freq = 190; v->pitchDrop = 0.995f; v->noiseMix = 0.75f; v->decay = 0.18f; }
        else if (note == 42 || note == 44) { v->noiseMix = 1.0f; v->decay = 0.05f; v->amp *= 0.5f; }
        else if (note == 46) { v->noiseMix = 1.0f; v->decay = 0.25f; v->amp *= 0.5f; }
        else if (note == 49 || note == 51 || note == 52 || note == 55 || note == 57 || note == 59)
        { v->noiseMix = 1.0f; v->decay = 0.9f; v->amp *= 0.45f; }
        else if (note >= 41 && note <= 50) { v->freq = 70 + (note - 41) * 18; v->pitchDrop = 0.985f; v->noiseMix = 0.15f; v->decay = 0.3f; }
        else { v->noiseMix = 0.6f; v->freq = 300; v->decay = 0.12f; }
        return;
    }
    int prog = g_mchan[ch].program;
    if (prog < 8) { v->wave = W_TRI; v->sustain = 0.25f; v->decay = 0.8f; }
    else if (prog < 16) { v->wave = W_SINE; v->sustain = 0; v->decay = 0.6f; }
    else if (prog < 24) { v->wave = W_SQUARE; v->sustain = 0.8f; v->amp *= 0.6f; }
    else if (prog < 32) {
        if (prog >= 29) { v->wave = W_DIST; v->sustain = 0.8f; v->amp *= 0.7f; }
        else { v->wave = W_TRI; v->sustain = 0.3f; v->decay = 0.6f; }
    }
    else if (prog < 40) { v->wave = W_TRI; v->sustain = 0.8f; v->amp *= 1.3f; }
    else if (prog < 56) { v->wave = W_SAW; v->attack = 0.06f; v->amp *= 0.6f; }
    else if (prog < 64) { v->wave = W_SAW; v->attack = 0.02f; v->amp *= 0.7f; }
    else if (prog < 80) { v->wave = W_SQUARE; v->attack = 0.02f; v->amp *= 0.5f; }
    else if (prog < 88) { v->wave = W_SQUARE; v->amp *= 0.55f; }
    else if (prog < 96) { v->wave = W_SAW; v->attack = 0.25f; v->release = 0.5f; v->amp *= 0.5f; }
    else { v->wave = W_TRI; }
}

static void NoteOff(int ch, int note)
{
    for (int i = 0; i < NUM_VOICES; i++)
        if (g_voices[i].active && g_voices[i].channel == ch && g_voices[i].note == note && !g_voices[i].releasing)
            g_voices[i].releasing = 1;
}

static void HandleEvent(const midievent_t *e)
{
    int ch = e->status & 0x0f;
    switch (e->status & 0xf0)
    {
    case 0x80: NoteOff(ch, e->d1); break;
    case 0x90: if (e->d2) NoteOn(ch, e->d1, e->d2); else NoteOff(ch, e->d1); break;
    case 0xb0:
        if (e->d1 == 7) g_mchan[ch].volume = e->d2 / 127.0f;
        else if (e->d1 == 11) g_mchan[ch].expression = e->d2 / 127.0f;
        else if (e->d1 == 10) g_mchan[ch].pan = e->d2 / 127.0f;
        else if (e->d1 == 120 || e->d1 == 123)
            for (int i = 0; i < NUM_VOICES; i++) if (g_voices[i].channel == ch) g_voices[i].releasing = 1;
        break;
    case 0xc0: g_mchan[ch].program = e->d1; break;
    case 0xe0: g_mchan[ch].bend = ((((int)e->d2 << 7) | e->d1) - 8192) / 8192.0f * 2.0f; break;
    default: break;
    }
}

static float RenderVoice(voice_t *v, float dt)
{
    // Envelope: attack -> exponential decay to sustain -> release on note-off
    if (v->releasing)
    {
        v->env -= dt / v->release;
        if (v->env <= 0) { v->active = 0; return 0; }
    }
    else if (v->stage == 0)
    {
        v->env += dt / v->attack;
        if (v->env >= 1.0f) { v->env = 1.0f; v->stage = 1; }
    }
    else
    {
        v->env -= dt / v->decay * (v->env - v->sustain + 0.02f);
        if (v->env < v->sustain) v->env = v->sustain;
        if (v->env < 0.001f) { v->active = 0; return 0; }
    }

    float bend = (v->wave == W_DRUM) ? 1.0f : powf(2.0f, g_mchan[v->channel].bend / 12.0f);
    float f = v->freq * bend;
    if (v->pitchDrop > 0) { v->freq *= powf(v->pitchDrop, dt * 441.0f); if (v->freq < 30) v->freq = 30; }
    v->phase += f * dt;
    v->phase -= floorf(v->phase);
    float ph = v->phase, s;
    switch (v->wave)
    {
    case W_SINE: s = sinf(ph * 6.2831853f); break;
    case W_TRI: s = 4.0f * fabsf(ph - 0.5f) - 1.0f; break;
    case W_SAW: s = 2.0f * ph - 1.0f; break;
    case W_SQUARE: s = ph < 0.5f ? 0.7f : -0.7f; break;
    case W_DIST: s = tanhf(4.0f * (2.0f * ph - 1.0f)) * 0.8f; break;
    default: {
        v->noise = v->noise * 1664525u + 1013904223u;
        float noise = (int32_t)v->noise / 2147483648.0f;
        s = sinf(ph * 6.2831853f) * (1.0f - v->noiseMix) + noise * v->noiseMix;
    }
    }
    return s * v->env * v->amp;
}

static void Music_Render(float *L, float *R, int frames, double rate)
{
    if (!g_song || !g_musicPlaying || g_musicPaused) return;
    float dt = (float)(1.0 / rate);
    const int block = 32;
    for (int off = 0; off < frames; off += block)
    {
        int n = frames - off < block ? frames - off : block;
        g_songTime += n / rate;
        while (g_songPos < g_song->count && g_song->ev[g_songPos].time <= g_songTime)
            HandleEvent(&g_song->ev[g_songPos++]);
        if (g_songTime >= g_song->length)
        {
            if (g_looping) { ResetChannels(); g_songPos = 0; g_songTime = 0; }
            else { g_musicPlaying = 0; return; }
        }
        for (int i = 0; i < NUM_VOICES; i++)
        {
            voice_t *v = &g_voices[i];
            if (!v->active) continue;
            midichan_t *c = &g_mchan[v->channel];
            float g = 0.16f * g_musicVolume * c->volume * c->expression;
            float gl = g * sqrtf(1.0f - c->pan), gr = g * sqrtf(c->pan);
            for (int k = 0; k < n && v->active; k++)
            {
                float s = RenderVoice(v, dt);
                L[off + k] += s * gl; R[off + k] += s * gr;
            }
        }
    }
}

static boolean Music_Init(void)
{
    ResetChannels();
    printf("Montex: MIDI synthesizer ready (%d voices)\n", NUM_VOICES);
    return true;
}

static void Music_Shutdown(void)
{
    pthread_mutex_lock(&g_audioLock);
    g_musicPlaying = 0; g_song = NULL;
    pthread_mutex_unlock(&g_audioLock);
}

static void Music_SetVolume(int volume)
{
    pthread_mutex_lock(&g_audioLock);
    g_musicVolume = volume / 127.0f;
    pthread_mutex_unlock(&g_audioLock);
}

static void Music_Pause(void) { pthread_mutex_lock(&g_audioLock); g_musicPaused = 1; pthread_mutex_unlock(&g_audioLock); }
static void Music_Resume(void) { pthread_mutex_lock(&g_audioLock); g_musicPaused = 0; pthread_mutex_unlock(&g_audioLock); }

static void *Music_Register(void *data, int len)
{
    song_t *s = ParseMidi(data, len);
    if (!s) fprintf(stderr, "Montex: music lump is not a MIDI file, skipped\n");
    else printf("Montex: song registered (%d events, %.1fs)\n", s->count, s->length);
    return s;
}

static void Music_Unregister(void *handle)
{
    song_t *s = handle;
    if (!s) return;
    pthread_mutex_lock(&g_audioLock);
    if (g_song == s) { g_song = NULL; g_musicPlaying = 0; }
    pthread_mutex_unlock(&g_audioLock);
    free(s->ev); free(s);
}

static void Music_Play(void *handle, boolean looping)
{
    pthread_mutex_lock(&g_audioLock);
    ResetChannels();
    g_song = handle; g_songPos = 0; g_songTime = 0;
    g_looping = looping; g_musicPlaying = handle != NULL;
    pthread_mutex_unlock(&g_audioLock);
}

static void Music_Stop(void)
{
    pthread_mutex_lock(&g_audioLock);
    g_musicPlaying = 0; ResetChannels();
    pthread_mutex_unlock(&g_audioLock);
}

static boolean Music_IsPlaying(void) { return g_musicPlaying; }

static snddevice_t g_musicDevices[] = { SNDDEVICE_SB, SNDDEVICE_GENMIDI, SNDDEVICE_ADLIB };

music_module_t DG_music_module = {
    g_musicDevices, (int)(sizeof(g_musicDevices) / sizeof(g_musicDevices[0])),
    Music_Init, Music_Shutdown, Music_SetVolume, Music_Pause, Music_Resume,
    Music_Register, Music_Unregister, Music_Play, Music_Stop, Music_IsPlaying, NULL,
};

// =====================================================================
// Output (called from the CoreAudio render thread)
// =====================================================================

void MX_AudioRender(float *L, float *R, int frames, double rate)
{
    memset(L, 0, frames * sizeof(float));
    memset(R, 0, frames * sizeof(float));
    if (MX_GetState() == MX_STATE_PAUSED) return;
    pthread_mutex_lock(&g_audioLock);
    if (g_soundReady)
    {
        for (int c = 0; c < NUM_CHANNELS; c++)
        {
            channel_t *ch = &g_channels[c];
            if (!ch->active || !ch->sfx) continue;
            uint64_t step = (uint64_t)((ch->sfx->rate / rate) * 65536.0);
            for (int i = 0; i < frames; i++)
            {
                uint32_t idx = (uint32_t)(ch->pos >> 16);
                if (idx >= ch->sfx->count) { ch->active = 0; break; }
                float s = (ch->sfx->samples[idx] - 128) / 128.0f;
                L[i] += s * ch->gainL * 0.6f; R[i] += s * ch->gainR * 0.6f;
                ch->pos += step;
            }
        }
    }
    Music_Render(L, R, frames, rate);
    pthread_mutex_unlock(&g_audioLock);
    for (int i = 0; i < frames; i++)
    {
        if (L[i] > 1) L[i] = 1; else if (L[i] < -1) L[i] = -1;
        if (R[i] > 1) R[i] = 1; else if (R[i] < -1) R[i] = -1;
    }
}
