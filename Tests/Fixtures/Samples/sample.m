// A small Objective-C file, enough of the language to colour.
#import <Foundation/Foundation.h>

static NSString *const kSeparator = @" ";

@interface WordCounter : NSObject
- (NSUInteger)countWordsIn:(NSString *)text;
@end

@implementation WordCounter
- (NSUInteger)countWordsIn:(NSString *)text {
  NSArray<NSString *> *words = [text componentsSeparatedByString:kSeparator];
  return words.count;
}
@end

int main(void) {
  @autoreleasepool {
    WordCounter *counter = [WordCounter new];
    NSLog(@"%lu words", (unsigned long)[counter countWordsIn:@"the quick brown fox"]);
  }
  return 0;
}
