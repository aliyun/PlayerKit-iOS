//
//  AiEducationMarkdownRenderer.m
//  AliPlayerKit
//
//  Created by keria on 2026/7/28.
//  Copyright © 2026 Alibaba Cloud. All rights reserved.
//

#import "AiEducationMarkdownRenderer.h"
#import "AiEducationMarkdownEngine.h"
#import "AiEducationColorConstants.h"
#import <AntMarkdown/AntMarkdown.h>

@implementation AiEducationMarkdownRenderer

#pragma mark - Lifecycle

+ (instancetype)sharedRenderer {
    static AiEducationMarkdownRenderer *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AiEducationMarkdownRenderer alloc] init];
    });
    return instance;
}

#pragma mark - Public Methods

- (UIView *)createMarkdownView {
    // AntMarkdown 渲染视图：富文本 + 文本附件（代码块 / 表格 / 公式），
    // 关闭滚动与编辑，供 cell / header 以普通 UIView 方式嵌入
    UITextView *textView = [[UITextView alloc] initWithFrame_ant_mark:CGRectZero];
    textView.scrollEnabled = NO;
    textView.editable = NO;
    textView.selectable = YES;
    textView.backgroundColor = [UIColor clearColor];
    textView.showsHorizontalScrollIndicator = NO;
    textView.showsVerticalScrollIndicator = NO;
    // 关联样式表 id，供引用块布局查找缩进
    ((AMLayoutManager *)textView.layoutManager).styleId = AiEducationMarkdownStyleId;
    return textView;
}

- (CGFloat)renderMarkdown:(nullable NSString *)markdown
                 intoView:(UIView *)view
                    width:(CGFloat)width {
    if (markdown.length == 0 || width <= 0) {
        if ([view isKindOfClass:[UITextView class]]) {
            [(UITextView *)view setAttributedText_ant_mark:nil];
        }
        return 0;
    }

    // 渲染由 AntMarkdown (cmark-gfm) 引擎完成，失败返回 nil 走降级
    NSAttributedString *rendered = [[AiEducationMarkdownEngine shared] render:markdown];

    if (rendered && [view isKindOfClass:[UITextView class]]) {
        UITextView *textView = (UITextView *)view;
        [textView setAttributedText_ant_mark:rendered];
        CGSize fitSize = [textView sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
        return ceil(fitSize.height);
    }

    // 降级：原文 + 正文样式，按宽度计算高度
    if ([view isKindOfClass:[UILabel class]]) {
        UILabel *label = (UILabel *)view;
        label.attributedText = [[NSAttributedString alloc] initWithString:markdown
                                                               attributes:[self bodyAttributes]];
        CGSize fitSize = [label sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
        return ceil(fitSize.height);
    }

    return 0;
}

#pragma mark - Private Methods

// 降级正文样式
- (NSDictionary *)bodyAttributes {
    return @{
        NSFontAttributeName: [UIFont systemFontOfSize:13],
        NSForegroundColorAttributeName: AiEducationBodyTextColor(),
    };
}

@end
