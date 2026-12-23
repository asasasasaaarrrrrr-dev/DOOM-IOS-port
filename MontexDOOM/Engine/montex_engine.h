// Montex DOOM — C API between the doomgeneric engine and the iOS layer.
#ifndef MONTEX_ENGINE_H
#define MONTEX_ENGINE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum {
    MX_STATE_IDLE = 0,
    MX_STATE_STARTING = 1,
    MX_STATE_RUNNING = 2,
    MX_STATE_PAUSED = 3,
    MX_STATE_STOPPED = 4,   // player chose Quit in the DOOM menu
    MX_STATE_ERROR = 5      // I_Error was raised by the engine
} MXEngineState;

// Doom key codes used by the touch controls (same values as doomkeys.h).
enum {
    MX_KEY_FIRE = 0xa3, MX_KEY_USE = 0xa2, MX_KEY_ENTER = 13, MX_KEY_ESCAPE = 27,
    MX_KEY_TAB = 9, MX_KEY_UP = 0xad, MX_KEY_DOWN = 0xaf, MX_KEY_LEFT = 0xac,
    MX_KEY_RIGHT = 0xae, MX_KEY_NEXTWEAPON = 0x80 + 0x52, MX_KEY_YES = 'y', MX_KEY_NO = 'n'
};

// Starts the engine on its own thread (8 MB stack). Can be called once per process.
// iwadPath and modPath are absolute paths; modPath is NULL for the base game.
// dataDir is writable and separate for each mod; episode=0 means Doom II.
int  MX_Start(const char *iwadPath, const char *dataDir,
              const char *modPath, int episode, int mapNumber);
MXEngineState MX_GetState(void);
const char *MX_LastError(void);

void MX_SetPaused(int paused);

// Touch input. Values are in -1..1 (y < 0 = forward).
void MX_SetMove(float x, float y);
void MX_SetLook(float x);
void MX_Key(unsigned char doomKey, int pressed);
int  MX_MenuActive(void);

// Video: XRGB8888 (little-endian BGRX in memory).
int  MX_FrameWidth(void);
int  MX_FrameHeight(void);
// Copies the newest frame into dst if it is newer than *seq. Returns 1 when copied.
int  MX_CopyFrame(uint32_t *dst, uint32_t *seq);

// Audio: renders SFX + music into two float buffers (called from the audio thread).
void MX_AudioRender(float *left, float *right, int frames, double sampleRate);

#ifdef __cplusplus
}
#endif

#endif
