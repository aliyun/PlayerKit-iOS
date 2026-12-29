//
//  AiEducationMarkdownEngine.m
//  AliPlayerKit
//
//  Created by keria on 2026/8/19.
//  Copyright © 2026 Alibaba Cloud. All rights reserved.
//

#import "AiEducationMarkdownEngine.h"
#import <AntMarkdown/AntMarkdown.h>

NSString * const AiEducationMarkdownStyleId = @"AiEducation";

@interface AiEducationMarkdownEngine ()

@property (nonatomic, strong) AMTextStyles *styles;

@end

@implementation AiEducationMarkdownEngine

#pragma mark - Lifecycle

+ (instancetype)shared {
    static AiEducationMarkdownEngine *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AiEducationMarkdownEngine alloc] initPrivate];
    });
    return instance;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _styles = [self configuredStyles];
    }
    return self;
}

#pragma mark - Public Methods

- (nullable NSAttributedString *)render:(NSString *)markdown {
    if (markdown.length == 0) {
        return nil;
    }
    @try {
        CMDocument *document = [[CMDocument alloc] initWithString:markdown
                                                         options:CMDocumentOptionsDefault | CMDocumentOptionsUnsafe];
        AMAttributedStringRenderer *renderer = [[AMAttributedStringRenderer alloc] initWithDocument:document
                                                                                        attributes:self.styles];
        return [renderer render];
    } @catch (NSException *exception) {
        return nil;
    }
}

#pragma mark - Private Methods

- (AMTextStyles *)configuredStyles {
    AMTextStyles *styles = [AMTextStyles defaultStyles];

    // 正文：systemFont 13pt，白 0.8 透明度（深色主题）
    styles.baseTextAttributes.stringAttributes[NSFontAttributeName] = [UIFont systemFontOfSize:13];
    styles.baseTextAttributes.stringAttributes[NSForegroundColorAttributeName] = [UIColor colorWithWhite:1.0 alpha:0.8];

    // 标题：加粗 18/16/15/14/13/13，白色
    void (^heading)(CMStyleAttributes *, CGFloat) = ^(CMStyleAttributes *attrs, CGFloat size) {
        attrs.stringAttributes[NSFontAttributeName] = [UIFont boldSystemFontOfSize:size];
        attrs.stringAttributes[NSForegroundColorAttributeName] = [UIColor whiteColor];
    };
    heading(styles.h1Attributes, 18);
    heading(styles.h2Attributes, 16);
    heading(styles.h3Attributes, 15);

    // 代码块与行内代码：Menlo 12pt
    UIFont *codeFont = [UIFont fontWithName:@"Menlo" size:12] ?: [UIFont fontWithName:@"Courier" size:12];
    styles.codeBlockAttributes.stringAttributes[NSFontAttributeName] = codeFont;
    styles.inlineCodeAttributes.stringAttributes[NSFontAttributeName] = codeFont;

    // 代码块容器样式（自定义 key，供 AMMarkdownCodeView 读取）
    styles.codeBlockAttributes.stringAttributes[@"backgroundColor"] = [UIColor colorWithWhite:0.94 alpha:1.0];
    styles.codeBlockAttributes.stringAttributes[@"headerBackgroundColor"] = [UIColor colorWithWhite:0.90 alpha:1.0];
    styles.codeBlockAttributes.stringAttributes[@"borderWidth"] = @(0.5);
    styles.codeBlockAttributes.stringAttributes[@"borderColor"] = [UIColor colorWithWhite:0.85 alpha:1.0];
    styles.codeBlockAttributes.stringAttributes[@"titleFontColor"] = [UIColor grayColor];

    // 行内代码：暗红前景 + 浅灰背景
    styles.inlineCodeAttributes.stringAttributes[NSForegroundColorAttributeName] =
        [UIColor colorWithRed:0.78 green:0.14 blue:0.18 alpha:1.0];
    styles.inlineCodeAttributes.stringAttributes[@"backgroundColor"] = [UIColor colorWithWhite:0.94 alpha:1.0];

    // 链接：蓝色
    styles.linkAttributes.stringAttributes[NSForegroundColorAttributeName] =
        [UIColor colorWithRed:0.0 green:0.478 blue:1.0 alpha:1.0];

    // 引用块：13pt 斜体 + 白 0.8 透明度
    styles.blockQuoteAttributes.stringAttributes[NSFontAttributeName] = [UIFont italicSystemFontOfSize:13];
    styles.blockQuoteAttributes.stringAttributes[NSForegroundColorAttributeName] = [UIColor colorWithWhite:1.0 alpha:0.8];

    // 列表 bullet 对齐正文
    styles.listBulletAttributes.stringAttributes[NSFontAttributeName] = [UIFont systemFontOfSize:13];

    // 表格：浅色描边与表头底色
    styles.tableHeaderAttributes.stringAttributes[NSBackgroundColorAttributeName] = [UIColor colorWithWhite:0.93 alpha:1.0];
    styles.tableCellAttributes.stringAttributes[@"borderColor"] = [UIColor colorWithWhite:0.85 alpha:1.0];

    // 注册样式表，供 AMLayoutManager 按 styleId 查找（引用块缩进）
    [AMTextStyles setAMStylesWithId:AiEducationMarkdownStyleId styles:styles];

    return styles;
}

@end
