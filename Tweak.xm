#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

@interface TabController : NSObject
- (void)_newTabFromTabViewButton;
- (void)closeTab;
@end

@interface BrowserController : UIViewController
- (TabController *)tabController;
- (void)createNewTab;
- (void)navigationBarURLWasTapped:(id)sender completionHandler:(id)completionHandler;
@end

@interface BrowserToolbar : UIToolbar
@end

static BrowserController *CTBrowserControllerForToolbar(UIResponder *responder) {
    Class browserClass = objc_getClass("BrowserController");
    if (browserClass == Nil) return nil;
    for (UIResponder *current = responder; current != nil; current = [current nextResponder]) {
        if ([current isKindOfClass:browserClass]) return (BrowserController *)current;
    }
    return nil;
}

%hook BrowserToolbar

- (void)setItems:(NSArray<UIBarButtonItem *> *)items animated:(BOOL)animated {
    NSMutableArray<UIBarButtonItem *> *updated = items ? [items mutableCopy] : [NSMutableArray array];
    SEL closeAction = @selector(ct_closeCurrentTab:);
    BOOL alreadyAdded = NO;
    for (UIBarButtonItem *item in updated) {
        if (item.target == self && item.action == closeAction) {
            alreadyAdded = YES;
            break;
        }
    }

    if (!alreadyAdded) {
        UIBarButtonItem *button = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemTrash
                                                                                target:self
                                                                                action:closeAction];
        SEL longPressSetter = sel_registerName("_sf_setTarget:longPressAction:");
        if ([button respondsToSelector:longPressSetter]) {
            ((void (*)(id, SEL, id, SEL))objc_msgSend)(button, longPressSetter, self, @selector(ct_openNewTab:));
        }
        NSUInteger insertionIndex = updated.count > 3 ? updated.count - 3 : 0;
        [updated insertObject:button atIndex:insertionIndex];
    }

    %orig(updated, animated);
}

%new
- (void)ct_closeCurrentTab:(id)sender {
    BrowserController *browser = CTBrowserControllerForToolbar(self);
    TabController *tabs = [browser tabController];
    if ([tabs respondsToSelector:@selector(closeTab)]) [tabs closeTab];
}

%new
- (void)ct_openNewTab:(id)sender {
    BrowserController *browser = CTBrowserControllerForToolbar(self);
    TabController *tabs = [browser tabController];
    if ([tabs respondsToSelector:@selector(_newTabFromTabViewButton)]) {
        [tabs _newTabFromTabViewButton];
    } else if ([browser respondsToSelector:@selector(createNewTab)]) {
        [browser createNewTab];
    } else {
        return;
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        if ([browser respondsToSelector:@selector(navigationBarURLWasTapped:completionHandler:)]) {
            [browser navigationBarURLWasTapped:nil completionHandler:nil];
        }
    });
}

%end

%ctor {
    @autoreleasepool {
        if (objc_getClass("BrowserToolbar") != Nil && objc_getClass("TabController") != Nil) {
            %init;
        }
    }
}
