//
//  AiEducationMarkdownEngine.h
//  AliPlayerKit
//
//  Created by keria on 2026/8/19.
//  Copyright © 2026 Alibaba Cloud. All rights reserved.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// AI 教育场景 Markdown 渲染引擎。
///
/// 基于 AntMarkdown（cmark-gfm）将 Markdown 渲染为富文本，
/// 支持 GFM 表格、代码块、数学公式与内联彩色标签（<font color> / <span style="color:">）。
@interface AiEducationMarkdownEngine : NSObject

/// 引擎单例。
+ (instancetype)shared;

/// 引擎初始化时注册的样式表 id，供 AMLayoutManager 关联查找（引用块缩进等）。
extern NSString * const AiEducationMarkdownStyleId;

/// 将 Markdown 文本渲染为富文本。
/// @param markdown Markdown 原文
/// @return 渲染后的富文本；失败时返回 nil
- (nullable NSAttributedString *)render:(NSString *)markdown;

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
