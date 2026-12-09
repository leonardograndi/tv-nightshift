// tv-nightshift: mirrors macOS Night Shift onto external displays (TVs)
// by applying a warm gamma table through CoreGraphics.
//
// Usage:
//   tv-nightshift            run as an agent (loop)
//   tv-nightshift status     show Night Shift and display state
//   tv-nightshift on|off     turn system Night Shift on/off
//   tv-nightshift selftest   check the color math
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <math.h>
#import <assert.h>

// Layout of CoreBrightness' private status struct; only the first fields are read.
typedef struct {
    BOOL active; BOOL enabled; BOOL sunSchedulePermitted; int mode;
    int schedule[4]; unsigned long long disableFlags; BOOL available;
} BLStatus;

static id client;

static void readStatus(BLStatus *s, float *strength) {
    ((BOOL(*)(id, SEL, BLStatus *))objc_msgSend)(client, sel_registerName("getBlueLightStatus:"), s);
    ((BOOL(*)(id, SEL, float *))objc_msgSend)(client, sel_registerName("getStrength:"), strength);
}

// Color temperature (K) -> RGB multipliers (Tanner Helland's algorithm).
static void kelvinToRGB(double k, double *r, double *g, double *b) {
    double t = k / 100.0, R, G, B;
    R = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592);
    G = t <= 66 ? 99.4708025861 * log(t) - 161.1195681661 : 288.1221695283 * pow(t - 60, -0.0755148492);
    B = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307);
    *r = fmin(fmax(R, 0), 255) / 255.0; *g = fmin(fmax(G, 0), 255) / 255.0; *b = fmin(fmax(B, 0), 255) / 255.0;
}

// Night Shift strength (0..1) -> temperature. 0 = 6500K, 1 = 2700K (close to the macOS slider).
static double strengthToKelvin(float s) { return 6500.0 - fmax(0, fmin(1, s)) * 3800.0; }

// Strength -> gamma multipliers, normalized so 6500K is neutral white.
static void strengthToRGB(float s, double *rm, double *gm, double *bm) {
    double r65, g65, b65, r, g, b;
    kelvinToRGB(6500, &r65, &g65, &b65);
    kelvinToRGB(strengthToKelvin(s), &r, &g, &b);
    *rm = fmin(1, r / r65); *gm = fmin(1, g / g65); *bm = fmin(1, b / b65);
}

static void applyToDisplay(CGDirectDisplayID d, double rm, double gm, double bm) {
    CGGammaValue r[256], g[256], b[256];
    for (int i = 0; i < 256; i++) { float v = i / 255.f; r[i] = v * rm; g[i] = v * gm; b[i] = v * bm; }
    CGSetDisplayTransferByTable(d, 256, r, g, b);
}

static BOOL tableMatches(CGDirectDisplayID d, double rm, double gm, double bm) {
    CGGammaValue r[256], g[256], b[256]; uint32_t c = 0;
    if (CGGetDisplayTransferByTable(d, 256, r, g, b, &c) != kCGErrorSuccess || c == 0) return NO;
    return fabs(r[c - 1] - rm) < 0.01 && fabs(g[c - 1] - gm) < 0.01 && fabs(b[c - 1] - bm) < 0.01;
}

static void syncDisplays(BOOL verbose) {
    BLStatus s = {0}; float strength = 0;
    readStatus(&s, &strength);
    double rm = 1, gm = 1, bm = 1;
    if (s.enabled) strengthToRGB(strength, &rm, &gm, &bm);
    CGDirectDisplayID ids[16]; uint32_t n = 0;
    CGGetOnlineDisplayList(16, ids, &n);
    for (uint32_t i = 0; i < n; i++) {
        if (CGDisplayIsBuiltin(ids[i])) continue;
        if (!tableMatches(ids[i], rm, gm, bm)) {
            applyToDisplay(ids[i], rm, gm, bm);
            NSLog(@"display %u: Night Shift %@ (strength %.2f) -> RGB %.2f/%.2f/%.2f",
                  ids[i], s.enabled ? @"on" : @"off", strength, rm, gm, bm);
        } else if (verbose) {
            printf("external display %u: RGB %.2f/%.2f/%.2f (ok)\n", ids[i], rm, gm, bm);
        }
    }
}

static int selftest(void) {
    double r, g, b, r2, g2, b2;
    strengthToRGB(0, &r, &g, &b);
    assert(fabs(r - 1) < 1e-9 && fabs(g - 1) < 1e-9 && fabs(b - 1) < 1e-9);  // strength 0 = neutral
    strengthToRGB(0.5, &r, &g, &b);
    assert(r == 1 && g < 1 && b < g);                                         // warm: red > green > blue
    strengthToRGB(1, &r2, &g2, &b2);
    assert(b2 < b && g2 < g);                                                 // stronger = warmer
    puts("selftest ok");
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSString *cmd = argc > 1 ? @(argv[1]) : @"";
        if ([cmd isEqualToString:@"selftest"]) return selftest();

        if (!dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)) {
            fprintf(stderr, "CoreBrightness unavailable\n"); return 1;
        }
        client = [NSClassFromString(@"CBBlueLightClient") new];

        if ([cmd isEqualToString:@"on"] || [cmd isEqualToString:@"off"]) {
            BOOL on = [cmd isEqualToString:@"on"];
            ((BOOL(*)(id, SEL, BOOL))objc_msgSend)(client, sel_registerName("setEnabled:"), on);
            printf("Night Shift %s\n", on ? "on" : "off");
            return 0;
        }
        if ([cmd isEqualToString:@"status"]) {
            BLStatus s = {0}; float st = 0; readStatus(&s, &st);
            printf("Night Shift: enabled=%d active=%d strength=%.2f (~%.0fK)\n", s.enabled, s.active, st, strengthToKelvin(st));
            syncDisplays(YES);
            return 0;
        }

        // ponytail: the 2 s poll also catches display reconnects/wake (gamma reset);
        // add CGDisplayRegisterReconfigurationCallback if a 2 s delay ever matters.
        syncDisplays(NO);
        [NSTimer scheduledTimerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *t) { syncDisplays(NO); }];
        [[NSRunLoop mainRunLoop] run];
    }
    return 0;
}
