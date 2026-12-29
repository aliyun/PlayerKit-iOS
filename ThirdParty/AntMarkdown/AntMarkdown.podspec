Pod::Spec.new do |s|
  s.name             = 'AntMarkdown'
  s.version          = '1.0.0'
  s.summary          = 'Markdown parser and renderer based on cmark-gfm (iOS part of antgroup FluidMarkdown).'

  s.description      = <<-DESC
AntMarkdown renders CommonMark/GFM markdown into NSAttributedString with
text attachments: headings, lists, tables, code blocks with highlighting,
LaTeX math formulas, footnotes, links, images, and selected HTML tags.
Vendored source from https://github.com/antgroup/FluidMarkdown (iOS/AntMarkdown).
                       DESC

  s.homepage         = 'https://github.com/antgroup/FluidMarkdown'
  s.license          = { :type => 'Apache-2.0', :file => 'LICENSE' }
  s.author           = { 'antgroup' => 'https://github.com/antgroup' }
  s.source           = { :git => 'https://github.com/antgroup/FluidMarkdown.git', :branch => 'main' }

  s.ios.deployment_target = '12.0'
  s.requires_arc = true
  # 静态框架：直接链接进宿主，避免 Xcode 26 archive 新布局下动态 framework
  # 产物不在 UninstalledProducts 导致 [CP] Embed Pods Frameworks rsync 失败
  s.static_framework = true

  s.source_files = 'Sources/**/*.{h,c,m,mm}'
  s.public_header_files = 'Sources/**/*.h'
  s.resources = 'Resources/**/*.bundle'

  # cmark-gfm C sources are vendored in Sources/External; silence their
  # warnings and non-modular-include diagnostics when built as a framework.
  s.pod_target_xcconfig = {
    'CLANG_WARN_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES' => 'NO',
    'GCC_WARN_INHIBIT_ALL_WARNINGS' => 'YES',
    'GCC_WARN_64_TO_32_BIT_CONVERSION' => 'NO',
  }
end
