// A 1920 x 1080 double-density screen for the picture job: the runner's own screen has no double-density mode,
// and Raycast's Window Capture needs one for Store-size pictures. Runs until the job ends.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)w height:(unsigned int)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic) unsigned int hiDPI;
@property(retain, nonatomic) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) dispatch_queue_t queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsWide, maxPixelsHigh, vendorID, productID, serialNum;
@property(nonatomic) CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@end
int main(void) {
  @autoreleasepool {
    CGDirectDisplayID old = CGMainDisplayID();
    CGVirtualDisplayDescriptor *d = [CGVirtualDisplayDescriptor new];
    d.queue = dispatch_get_main_queue();
    d.name = @"Shots"; d.maxPixelsWide = 3840; d.maxPixelsHigh = 2160;
    d.sizeInMillimeters = CGSizeMake(600, 340); d.vendorID = 0x1234; d.productID = 0x5678; d.serialNum = 1;
    CGVirtualDisplay *v = [[CGVirtualDisplay alloc] initWithDescriptor:d];
    CGVirtualDisplaySettings *s = [CGVirtualDisplaySettings new];
    s.hiDPI = 1;
    s.modes = @[ [[CGVirtualDisplayMode alloc] initWithWidth:1920 height:1080 refreshRate:60] ];
    printf("virtual display %u settings %d\n", v.displayID, [v applySettings:s]);
    sleep(2);
    CGDisplayConfigRef c;
    CGBeginDisplayConfiguration(&c);
    CGConfigureDisplayOrigin(c, v.displayID, 0, 0);
    CGConfigureDisplayOrigin(c, old, 1920, 0);
    printf("arranged %d\n", CGCompleteDisplayConfiguration(c, kCGConfigureForSession));
    sleep(2);
    CGDisplayModeRef m = CGDisplayCopyDisplayMode(v.displayID);
    printf("main %u mode %zux%zu points, %zux%zu pixels\n", CGMainDisplayID(), CGDisplayModeGetWidth(m), CGDisplayModeGetHeight(m), CGDisplayModeGetPixelWidth(m), CGDisplayModeGetPixelHeight(m));
    fflush(stdout);
    [[NSRunLoop mainRunLoop] run];
    dispatch_main();
    (void)v;
  }
}
