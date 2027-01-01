#include <AudioToolbox/AudioToolbox.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tinyasr.h"

static int drain(tinyasr_file *file) {
    const char *json;
    while ((json = tinyasr_file_next(file)) != NULL) {
        if (puts(json) == EOF) return 0;
    }
    return 1;
}

static int transcribe(tinyasr_file *file, const char *path) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)path, strlen(path), false);
    if (!url) {
        fputs("Could not open the recording.\n", stderr);
        return 0;
    }
    ExtAudioFileRef audio;
    OSStatus status = ExtAudioFileOpenURL(url, &audio);
    CFRelease(url);
    if (status != noErr) {
        fprintf(stderr, "Could not open the recording (%d).\n", (int)status);
        return 0;
    }
    AudioStreamBasicDescription format = {
        .mSampleRate = 16000,
        .mFormatID = kAudioFormatLinearPCM,
        .mFormatFlags = kAudioFormatFlagsNativeFloatPacked,
        .mBytesPerPacket = sizeof(float),
        .mFramesPerPacket = 1,
        .mBytesPerFrame = sizeof(float),
        .mChannelsPerFrame = 1,
        .mBitsPerChannel = 32,
    };
    status = ExtAudioFileSetProperty(audio, kExtAudioFileProperty_ClientDataFormat,
                                     sizeof(format), &format);
    while (status == noErr) {
        float samples[5120];
        UInt32 frames = sizeof(samples) / sizeof(samples[0]);
        AudioBufferList buffer = {1, {{1, sizeof(samples), samples}}};
        status = ExtAudioFileRead(audio, &frames, &buffer);
        if (status != noErr || frames == 0) break;
        tinyasr_file_push(file, samples, frames);
        if (!drain(file)) {
            ExtAudioFileDispose(audio);
            return 0;
        }
    }
    ExtAudioFileDispose(audio);
    if (status != noErr) {
        fprintf(stderr, "Could not read the recording (%d).\n", (int)status);
        return 0;
    }
    tinyasr_file_finish(file);
    return drain(file) && fflush(stdout) == 0;
}

/* Words while the user speaks: float samples at 16 kHz on stdin, one JSON array of events per line. */
static int listen_live(const tinyasr_models *model, const char *language) {
    char error[1024] = {0};
    tinyasr_session *session = tinyasr_session_new(model, language, NULL, 0, 0, error, sizeof(error));
    if (!session) {
        fprintf(stderr, "%s\n", error);
        return 0;
    }
    float samples[1600];
    size_t frames;
    int ok = 1;
    while (ok && (frames = fread(samples, sizeof(samples[0]), 1600, stdin)) > 0) {
        const char *json = tinyasr_session_push(session, samples, frames);
        if (json && strcmp(json, "[]") != 0) ok = puts(json) != EOF && fflush(stdout) == 0;
    }
    if (ok) {
        const char *json = tinyasr_session_finish(session);
        ok = !json || (puts(json) != EOF && fflush(stdout) == 0);
    }
    tinyasr_session_free(session);
    return ok;
}

int main(int argc, char **argv) {
    if (argc != 5) {
        fputs("Usage: tinyasr-transcribe MODEL VAD LANGUAGE RECORDING|-\n", stderr);
        return EXIT_FAILURE;
    }
    char error[1024] = {0};
    tinyasr_models *model = tinyasr_load_file(argv[1], argv[2], error, sizeof(error));
    if (!model) {
        fprintf(stderr, "%s\n", error);
        return EXIT_FAILURE;
    }
    tinyasr_set_threads(model, 4);
    if (strcmp(argv[4], "-") == 0) {
        int heard = listen_live(model, argv[3]);
        tinyasr_free(model);
        return heard ? EXIT_SUCCESS : EXIT_FAILURE;
    }
    tinyasr_file *file = tinyasr_file_new(model, argv[3], 0, error, sizeof(error));
    if (!file) fprintf(stderr, "%s\n", error);
    int ok = file && transcribe(file, argv[4]);
    if (file) tinyasr_file_free(file);
    tinyasr_free(model);
    return ok ? EXIT_SUCCESS : EXIT_FAILURE;
}
