
// Montex DOOM — doomgeneric platform layer for iOS.
// Runs the engine on a dedicated thread and exchanges input/video with the UI thread.

#include <pthread.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include "doomgeneric.h"
#include "doomkeys.h"
#include "d_event.h"
#include "m_controls.h"
#include "montex_engine.h"

extern boolean menuactive;

// ---------- shared state ----------
static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  g_pauseCond = PTHREAD_COND_INITIALIZER;
static volatile MXEngineState g_state = MX_STATE_IDLE;
static char g_error[512];
static char g_iwad[1024];
static char g_modPath[1024];
static char g_warpEpisode[4];
static char g_warpMap[4];
static int g_episode;
static int g_mapNumber;
static int  g_paused;
static jmp_buf g_exitJump;

// ---------- timing ----------
static uint64_t g_pausedTotalMs, g_pauseStartMs;

static uint64_t MonotonicMs(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000u + (uint64_t)(ts.tv_nsec / 1000000);
}

// ---------- input ----------
#define KEYQ 64

#define MX_KEY_FIRE 0xA3
#define MX_KEY_USE  0xA2

static struct {
    unsigned char key;
    unsigned char pressed;
} g_keys[KEYQ];

static int g_keyHead, g_keyTail;
static float g_moveX, g_moveY, g_lookX;
static int g_menuDir;

static void PushKeyLocked(unsigned char key, int pressed)
{
    int next = (g_keyHead + 1) % KEYQ;

    if (next == g_keyTail) {
        return;
    }

    g_keys[g_keyHead].key = key;
    g_keys[g_keyHead].pressed = (unsigned char)(pressed != 0);
    g_keyHead = next;
}

// Translate Montex virtual-button codes into the actual
// keys configured by the DOOM engine.
static unsigned char TranslateKey(unsigned char key)
{
    switch (key) {
        case MX_KEY_FIRE:
            return (unsigned char)key_fire;

        case MX_KEY_USE:
            return (unsigned char)key_use;

        default:
            return key;
    }
}

// ---------- video ----------
static uint32_t *g_frame;
static uint32_t g_frameSeq;

// ================= doomgeneric callbacks =================

void DG_Init(void)
{
    // Weapon cycling for the WPN button.
    key_nextweapon = KEY_INS;

    g_frame = calloc(
        DOOMGENERIC_RESX * DOOMGENERIC_RESY,
        sizeof(uint32_t)
    );

    printf(
        "Montex: video %dx%d XRGB8888\n",
        DOOMGENERIC_RESX,
        DOOMGENERIC_RESY
    );
}

void DG_DrawFrame(void)
{
    pthread_mutex_lock(&g_lock);

    memcpy(
        g_frame,
        DG_ScreenBuffer,
        DOOMGENERIC_RESX * DOOMGENERIC_RESY * sizeof(uint32_t)
    );

    g_frameSeq++;

    if (g_paused)
    {
        g_state = MX_STATE_PAUSED;
        g_pauseStartMs = MonotonicMs();

        while (g_paused) {
            pthread_cond_wait(&g_pauseCond, &g_lock);
        }

        g_pausedTotalMs += MonotonicMs() - g_pauseStartMs;
        g_state = MX_STATE_RUNNING;
    }

    pthread_mutex_unlock(&g_lock);
}

void DG_SleepMs(uint32_t ms)
{
    usleep(ms * 1000);
}

uint32_t DG_GetTicksMs(void)
{
    return (uint32_t)(MonotonicMs() - g_pausedTotalMs);
}

// Posts analog stick state as joystick and mouse events.
static void PostAnalogEvents(void)
{
    float mx, my, lx;
    int menu = menuactive;

    pthread_mutex_lock(&g_lock);
    mx = g_moveX;
    my = g_moveY;
    lx = g_lookX;
    pthread_mutex_unlock(&g_lock);

    if (menu)
    {
        int dir = 0;

        if (my < -0.6f) {
            dir = KEY_UPARROW;
        }
        else if (my > 0.6f) {
            dir = KEY_DOWNARROW;
        }
        else if (mx < -0.6f) {
            dir = KEY_LEFTARROW;
        }
        else if (mx > 0.6f) {
            dir = KEY_RIGHTARROW;
        }

        if (dir != g_menuDir)
        {
            pthread_mutex_lock(&g_lock);

            if (g_menuDir) {
                PushKeyLocked((unsigned char)g_menuDir, 0);
            }

            if (dir) {
                PushKeyLocked((unsigned char)dir, 1);
            }

            pthread_mutex_unlock(&g_lock);

            g_menuDir = dir;
        }

        return;
    }

    if (g_menuDir)
    {
        pthread_mutex_lock(&g_lock);
        PushKeyLocked((unsigned char)g_menuDir, 0);
        pthread_mutex_unlock(&g_lock);

        g_menuDir = 0;
    }

    event_t ev;

    float mag = mx * mx + my * my;

    ev.type = ev_joystick;
    ev.data1 = (mag > 0.72f) ? (1 << joybspeed) : 0;
    ev.data2 = 0;
    ev.data3 = (my < -0.25f) ? -1 : (my > 0.25f ? 1 : 0);
    ev.data4 = (mx < -0.25f) ? -1 : (mx > 0.25f ? 1 : 0);

    D_PostEvent(&ev);

    ev.type = ev_mouse;
    ev.data1 = 0;
    ev.data2 = (int)(lx * 130.0f);
    ev.data3 = 0;
    ev.data4 = 0;

    D_PostEvent(&ev);
}

int DG_GetKey(int *pressed, unsigned char *doomKey)
{
    int have = 0;

    pthread_mutex_lock(&g_lock);

    if (g_keyTail != g_keyHead)
    {
        *pressed = g_keys[g_keyTail].pressed;

        // Convert Montex USE/FIRE codes to DOOM's configured keys.
        *doomKey = TranslateKey(g_keys[g_keyTail].key);

        g_keyTail = (g_keyTail + 1) % KEYQ;
        have = 1;
    }

    pthread_mutex_unlock(&g_lock);

    if (!have) {
        PostAnalogEvents();
    }

    return have;
}

void DG_SetWindowTitle(const char *title)
{
    printf("Montex: title \"%s\"\n", title);
}

// ================= hooks called from patched i_system.c =================

void DG_PlatformFatal(const char *message)
{
    snprintf(
        g_error,
        sizeof(g_error),
        "%s",
        message ? message : "unknown error"
    );

    fprintf(stderr, "Montex: FATAL %s\n", g_error);

    g_state = MX_STATE_ERROR;
    longjmp(g_exitJump, 2);
}

void DG_PlatformQuit(void)
{
    printf("Montex: engine quit requested from menu\n");

    if (g_state != MX_STATE_ERROR) {
        g_state = MX_STATE_STOPPED;
    }

    longjmp(g_exitJump, 1);
}

// ================= engine thread =================

static void *EngineThread(void *arg)
{
    (void)arg;

    // Keep the storage alive for the lifetime of the engine and its globals.
    static char *argv[9];
    int argc = 0;
    argv[argc++] = "montexdoom";
    argv[argc++] = "-iwad";
    argv[argc++] = g_iwad;
    if (g_modPath[0] != '\0') {
        argv[argc++] = "-file";
        argv[argc++] = g_modPath;
        // Resource-only PWADs start at the normal game menu.
        if (g_mapNumber > 0) {
            argv[argc++] = "-warp";
            if (g_episode > 0) {
                argv[argc++] = g_warpEpisode;
            }
            argv[argc++] = g_warpMap;
        }
    }
    argv[argc] = NULL;

    if (setjmp(g_exitJump) == 0)
    {
        printf(
            "Montex: starting doomgeneric, IWAD=%s\n",
            g_iwad
        );

        doomgeneric_Create(argc, argv);

        g_state = MX_STATE_RUNNING;

        printf("Montex: main loop running\n");

        for (;;) {
            doomgeneric_Tick();
        }
    }

    fflush(stdout);

    return NULL;
}

int MX_Start(const char *iwadPath, const char *dataDir,
             const char *modPath, int episode, int mapNumber)
{
    if (g_state != MX_STATE_IDLE) {
        return 0;
    }

    if (!iwadPath || strlen(iwadPath) >= sizeof(g_iwad) ||
        (modPath && (strlen(modPath) >= sizeof(g_modPath) ||
          episode < 0 || episode > 4 || mapNumber < 0 ||
          (mapNumber == 0 && episode != 0) ||
          mapNumber > (episode == 0 ? 32 : 9)))) {
        snprintf(g_error, sizeof(g_error), "Invalid WAD path or map");
        return 0;
    }
    if (!dataDir || chdir(dataDir) != 0) {
        snprintf(g_error, sizeof(g_error), "Cannot open game data directory");
        return 0;
    }
    snprintf(g_iwad, sizeof(g_iwad), "%s", iwadPath);
    snprintf(g_modPath, sizeof(g_modPath), "%s", modPath ? modPath : "");
    g_episode = episode;
    g_mapNumber = mapNumber;
    snprintf(g_warpEpisode, sizeof(g_warpEpisode), "%d", episode);
    snprintf(g_warpMap, sizeof(g_warpMap), "%d", mapNumber);

    g_state = MX_STATE_STARTING;

    pthread_attr_t attr;
    pthread_t thread;

    pthread_attr_init(&attr);
    pthread_attr_setstacksize(&attr, 8 * 1024 * 1024);
    pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);

    int rc = pthread_create(
        &thread,
        &attr,
        EngineThread,
        NULL
    );

    pthread_attr_destroy(&attr);

    if (rc != 0)
    {
        snprintf(
            g_error,
            sizeof(g_error),
            "pthread_create failed (%d)",
            rc
        );

        g_state = MX_STATE_ERROR;

        return 0;
    }

    return 1;
}

MXEngineState MX_GetState(void)
{
    return g_state;
}

const char *MX_LastError(void)
{
    return g_error;
}

int MX_MenuActive(void)
{
    return menuactive ? 1 : 0;
}

int MX_FrameWidth(void)
{
    return DOOMGENERIC_RESX;
}

int MX_FrameHeight(void)
{
    return DOOMGENERIC_RESY;
}

void MX_SetPaused(int paused)
{
    pthread_mutex_lock(&g_lock);

    g_paused = paused;

    if (!paused) {
        pthread_cond_broadcast(&g_pauseCond);
    }

    pthread_mutex_unlock(&g_lock);
}

void MX_SetMove(float x, float y)
{
    pthread_mutex_lock(&g_lock);

    g_moveX = x;
    g_moveY = y;

    pthread_mutex_unlock(&g_lock);
}

void MX_SetLook(float x)
{
    pthread_mutex_lock(&g_lock);

    g_lookX = x;

    pthread_mutex_unlock(&g_lock);
}

void MX_Key(unsigned char doomKey, int pressed)
{
    pthread_mutex_lock(&g_lock);

    PushKeyLocked(doomKey, pressed);

    pthread_mutex_unlock(&g_lock);
}

int MX_CopyFrame(uint32_t *dst, uint32_t *seq)
{
    int copied = 0;

    pthread_mutex_lock(&g_lock);

    if (g_frame && g_frameSeq != *seq)
    {
        memcpy(
            dst,
            g_frame,
            DOOMGENERIC_RESX * DOOMGENERIC_RESY * sizeof(uint32_t)
        );

        *seq = g_frameSeq;
        copied = 1;
    }

    pthread_mutex_unlock(&g_lock);

    return copied;
}
