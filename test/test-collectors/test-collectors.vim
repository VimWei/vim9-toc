vim9script

source ../init.vim

# --- CollectExpr（foldmethod=expr，TOML 风格 foldexpr）---

def Test_expr_toml_siblings_and_nesting()
    setlocal foldmethod=expr
    setlocal foldexpr=TocTestTomlFold(v:lnum)
    setline(1, ['[server]', 'host = "localhost"', '[server.ssl]', 'enabled = true', '[database]'])
    assert_equal(['[server]', '| [server.ssl]', '[database]'], g:GetTocContent())
enddef

def Test_expr_empty_foldexpr_result()
    # 空 buffer：无任何折叠起点
    setlocal foldmethod=expr
    setlocal foldexpr=TocTestTomlFold(v:lnum)
    setline(1, ['just content', 'more content'])
    assert_equal([], g:GetTocContent())
enddef

# --- CollectMarker（foldmethod=marker，去掉行尾折叠标记）---

def Test_marker_strips_foldmarker()
    setlocal foldmethod=marker
    setlocal foldmarker={{{,}}}
    setline(1, ['# Top {{{1', 'x', '# Sub {{{2', 'y', '# Top2 {{{1'])
    assert_equal(['# Top', '| # Sub', '# Top2'], g:GetTocContent())
enddef

# --- CollectGeneric（foldmethod=syntax 走 foldlevel 跃迁）---

def Test_generic_syntax_siblings()
    # JSON 语法折叠：同级对象（CommitConfig / CommitLengthConfig）都应被识别，
    # 且各自的 properties 是其子级（回归：语法折叠的 sibling 会漏检）。
    setlocal filetype=json
    syntax on
    runtime! syntax/json.vim
    setlocal foldmethod=syntax
    setline(1, [
        \ '{',
        \ '  "$defs": {',
        \ '    "CommitConfig": {',
        \ '      "properties": {',
        \ '        "signOff": {',
        \ '          "type": "boolean"',
        \ '        }',
        \ '      }',
        \ '    },',
        \ '    "CommitLengthConfig": {',
        \ '      "properties": {',
        \ '        "show": {',
        \ '          "type": "boolean"',
        \ '        }',
        \ '      }',
        \ '    }',
        \ '  }',
        \ '}',
        \ ])
    assert_equal([
        \ '"$defs": {',
        \ '| "CommitConfig": {',
        \ '| | "properties": {',
        \ '| | | "signOff": {',
        \ '| "CommitLengthConfig": {',
        \ '| | "properties": {',
        \ '| | | "show": {',
        \ ], g:GetTocContent())
enddef

# --- CollectIndent（foldmethod=manual/indent 时的缩进兜底）---

def Test_indent_fallback()
    setlocal foldmethod=manual
    setlocal shiftwidth=2
    setline(1, ['top1', '  child', 'top2', '  child2'])
    # 有子节点的行 + 所有非顶层行都应入选（叶子标题不能丢）
    assert_equal(['top1', '| child', 'top2', '| child2'], g:GetTocContent())
enddef

def Test_indent_fallback_leaf_siblings()
    # 回归：同级标题里只有部分条目有子节点时，叶子条目（如书的 2.5～2.10 节）
    # 也必须出现；只按「下一行更缩进」筛选会让整批叶子标题消失。
    setlocal foldmethod=manual
    setlocal shiftwidth=4
    setline(1, [
        \ '第1章 概述',
        \ "\t1.1 有子节点",
        \ "\t\t1.1.1 子条",
        \ "\t1.2 叶子",
        \ "\t1.3 叶子",
        \ '第2章 公式',
        \ "\t2.1 有子节点",
        \ "\t\t2.1.1 子条",
        \ "\t2.2 叶子",
        \ ])
    assert_equal([
        \ '第1章 概述',
        \ '| 1.1 有子节点',
        \ '| | 1.1.1 子条',
        \ '| 1.2 叶子',
        \ '| 1.3 叶子',
        \ '第2章 公式',
        \ '| 2.1 有子节点',
        \ '| | 2.1.1 子条',
        \ '| 2.2 叶子',
        \ ], g:GetTocContent())
enddef

def Test_indent_fold_method_uses_indent_structure()
    # foldmethod=indent 时折叠只为「有子节点」的行建立，读 fold 会丢叶子标题和
    # 顶层条目；应直接按缩进结构收集。
    setlocal foldmethod=indent
    setlocal shiftwidth=2
    setline(1, ['top1', '  child', '    grand', 'top2', '  child2'])
    assert_equal(['top1', '| child', '| | grand', 'top2', '| child2'], g:GetTocContent())
enddef

def Test_indent_fallback_levels_follow_indent_rank()
    # 层级与 tabstop/shiftwidth 的组合解耦：shiftwidth=0（Go 风格）时 tab 缩进
    # 仍按缩进值排序得出连续层级（回归：此前 shiftwidth=0 会放大层级）。
    setlocal foldmethod=manual
    setlocal shiftwidth=0
    setlocal tabstop=4
    setline(1, ['func foo() {', "\tif err != nil {", "\t\treturn err"])
    assert_equal(['func foo() {', '| if err != nil {', '| | return err'], g:GetTocContent())
enddef

# --- 自定义 collector ---

def Test_custom_collector()
    setlocal filetype=myfmt
    toc#AddCollector('myfmt', 'TocTestCollector')
    assert_equal(['Hello', '| World'], g:GetTocContent())
enddef

# --- 报告 ---
g:RunTestInBuffer(function('Test_expr_toml_siblings_and_nesting'))
g:RunTestInBuffer(function('Test_expr_empty_foldexpr_result'))
g:RunTestInBuffer(function('Test_marker_strips_foldmarker'))
g:RunTestInBuffer(function('Test_generic_syntax_siblings'))
g:RunTestInBuffer(function('Test_indent_fallback'))
g:RunTestInBuffer(function('Test_indent_fallback_leaf_siblings'))
g:RunTestInBuffer(function('Test_indent_fold_method_uses_indent_structure'))
g:RunTestInBuffer(function('Test_indent_fallback_levels_follow_indent_rank'))
g:RunTestInBuffer(function('Test_custom_collector'))

if len(v:errors) > 0
    for err in v:errors
        echomsg err
    endfor
    cquit!
else
    echo 'test-collectors: All tests passed'
    quitall!
endif
