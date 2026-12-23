#include "Link.h"
#include <IOKit/hid/IOHIDManager.h>
#include <string.h>
#include <stdlib.h>

// Run the HID callbacks on the same worker thread that owns the connection.
struct Link {
    IOHIDManagerRef manager;
    IOHIDDeviceRef device;
    uint8_t input[64], reply[64], token[2];
    int received;
};

static void receive(void *ctx, IOReturn result, void *sender, IOHIDReportType type,
                    uint32_t id, uint8_t *data, CFIndex length) {
    Link *p = ctx;
    if (!result && length == 64 && !memcmp(data, p->token, 2)) {
        memcpy(p->reply,data,64);
        p->received = 1;
    }
}

void disconnectBoard(Link *p) {
    if (!p) return;
    if (p->device) {
        IOHIDDeviceUnscheduleFromRunLoop(p->device, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        IOHIDDeviceClose(p->device,0);
        CFRelease(p->device);
    }
    CFRelease(p->manager);
    free(p);
}

static int number(IOHIDDeviceRef d, CFStringRef key) {
    CFTypeRef v=IOHIDDeviceGetProperty(d,key);
    int n=0;
    if (v && CFGetTypeID(v)==CFNumberGetTypeID()) CFNumberGetValue(v,kCFNumberIntType,&n);
    return n;
}

Link *connectBoard(int *status) {
    *status=1;
    Link *p=calloc(1,sizeof(Link));
    if (!p) return NULL;
    p->manager=IOHIDManagerCreate(NULL,0);
    if (!p->manager) { free(p); return NULL; }
    // Only the vendor interface. Never open the typing or mouse interfaces.
    CFMutableDictionaryRef m=CFDictionaryCreateMutable(NULL,0,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    CFStringRef keys[]={CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage")};
    int values[]={0xff51,0x58};
    for (int i=0;i<2;i++) {
        CFNumberRef v=CFNumberCreate(NULL,kCFNumberIntType,&values[i]);
        CFDictionarySetValue(m,keys[i],v);
        CFRelease(v);
    }
    IOHIDManagerSetDeviceMatching(p->manager,m);
    CFRelease(m);
    CFSetRef devices=IOHIDManagerCopyDevices(p->manager);
    if (devices && CFSetGetCount(devices)==1) {
        IOHIDDeviceRef d;
        CFSetGetValues(devices,(const void **)&d);
        *status=3;
        if (number(d,CFSTR("MaxInputReportSize"))==64 && number(d,CFSTR("MaxOutputReportSize"))==64) {
            *status=IOHIDDeviceOpen(d,0);
            if (!*status) {
                p->device=(IOHIDDeviceRef)CFRetain(d);
                IOHIDDeviceRegisterInputReportCallback(d,p->input,64,receive,p);
                IOHIDDeviceScheduleWithRunLoop(d,CFRunLoopGetCurrent(),kCFRunLoopDefaultMode);
            }
        }
    } else if (devices && CFSetGetCount(devices)>1) *status=2;
    if (devices) CFRelease(devices);
    if (!p->device) { disconnectBoard(p); return NULL; }
    return p;
}

int exchangeReport(Link *p,const uint8_t *packet,uint8_t *reply) {
    memcpy(p->token,packet,2);
    p->received=0;
    IOReturn rc=IOHIDDeviceSetReport(p->device,kIOHIDReportTypeOutput,0,packet,64);
    if (rc) return rc;
    CFAbsoluteTime end=CFAbsoluteTimeGetCurrent()+0.8;
    while (!p->received && CFAbsoluteTimeGetCurrent()<end)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.01,true);
    if (!p->received) return -1;
    memcpy(reply,p->reply,64);
    return 0;
}

int usbID(Link *p, int product) {
    return number(p->device,product ? CFSTR("ProductID") : CFSTR("VendorID"));
}

#include <zlib.h>
int inflateConfig(const uint8_t *input, int count, uint8_t *out, int capacity) {
    z_stream stream={0};
    stream.next_in=(Bytef *)input;
    stream.avail_in=count;
    stream.next_out=out;
    stream.avail_out=capacity;
    if (inflateInit2(&stream,15+16)!=Z_OK) return -1;
    int rc=inflate(&stream,Z_FINISH);
    inflateEnd(&stream);
    return rc==Z_STREAM_END ? (int)stream.total_out : -1;
}
