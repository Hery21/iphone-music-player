#import "PLPage.h"

NSNotificationName const PLPageDidChange = @"PLPageDidChange";

@implementation PLRow

+ (PLRow *)rowOfKind:(PLRowKind)kind title:(NSString *)title {
    PLRow *row = [[PLRow alloc] init];
    row.kind = kind;
    row.title = title;
    return row;
}

+ (PLRow *)noteWithText:(NSString *)text {
    return [self rowOfKind:PLRowNote title:text];
}

+ (PLRow *)actionWithTitle:(NSString *)title icon:(NSString *)icon action:(void (^)(void))action {
    PLRow *row = [self rowOfKind:PLRowAction title:title];
    row.icon = icon;
    row.action = action;
    return row;
}

@end

@implementation PLPage

- (void)changed {
    [[NSNotificationCenter defaultCenter] postNotificationName:PLPageDidChange object:self];
}

@end
