from pathlib import Path
p = Path(r"D:\shift-pixel\deliverables\SHIFT_Web_v0.4\guide.html")
src = p.read_text(encoding="utf-8")

# 在「四、剧本系统」前插入发言人系统章节
anchor = '<h2>四、剧本系统</h2>'
section = '''<h2>四、发言人系统（同一件事不止一种说法）</h2>

<div class="card">
<p class="big"><b>每一段指令不是一段权威叙述，而是三份来源。</b></p>
<p>行政、在场者、值班记录各说一遍，三份都进报告，互不覆盖。玩家自己要判断谁的话覆盖到哪里。</p>
</div>

<h3>并排对照的样子</h3>

<table>
<tr><th style="width:80px">位置</th><th>说法</th></tr>
<tr><td>行政</td><td><b>隔离观察</b><br>出于秩序与安全考量，对当事人采取隔离观察，期限届满自动复核。</td></tr>
<tr><td>在场者</td><td><b>关起来</b><br>他们把我关在一间里，说等通知。通知一直没来。</td></tr>
</table>
<p style="color:#9bafad">「自动复核」在两边读起来不是一回事。</p>

<h3>阶段名也分两套</h3>
<p>顶部状态栏显示 <span class="k">行动中 / 在干</span>，不是只显示一个官方版本。</p>

<h3>任务名也分两套</h3>
<table>
<tr><th>档案上写的</th><th>实际在做的</th></tr>
<tr><td>配给整理</td><td>分饭</td></tr>
<tr><td>供水值守</td><td>看水</td></tr>
<tr><td>设施维护</td><td>修东西</td></tr>
<tr><td>记录核查 / 访谈</td><td>翻本子 / 找人说话</td></tr>
<tr><td>照料与协调</td><td>照看人</td></tr>
<tr><td>通讯 / 外部协商</td><td>跟外面搭话</td></tr>
<tr><td>休息 / 自主时段</td><td>歇一会儿</td></tr>
</table>

<h3>终局三段各有署名</h3>
<p>「职称与身份」归<strong>档案结论</strong>，「互助与社区」归<strong>在场者的版本</strong>，「记录与责任」归<strong>值班记录的版本</strong>。每段下面都写「这句话覆盖不到：……」，不给一个全知的总结。</p>

<h3>报告列表</h3>
<p>每条报告都带署名（行政 / 在场者 / 值班记录），点开能看到同一件事的另一种说法。实测 16 条报告 0 条未署名。</p>

'''
if anchor in src:
    src = src.replace(anchor, section + anchor, 1)
    # 章节编号后移
    for a, b in [("<h2>四、剧本系统</h2>", "<h2>五、剧本系统</h2>"),
                 ("<h2>五、姓名包系统</h2>", "<h2>六、姓名包系统</h2>"),
                 ("<h2>六、体素角色</h2>", "<h2>七、体素角色</h2>"),
                 ("<h2>七、新骨架长什么样</h2>", "<h2>八、新骨架长什么样</h2>"),
                 ("<h2>八、复验命令</h2>", "<h2>九、复验命令</h2>"),
                 ("<h2>九、已知限制</h2>", "<h2>十、已知限制</h2>")]:
        src = src.replace(a, b, 1)
    # 更新已知限制里的文本条目
    src = src.replace('<tr><td>文本重写</td><td><b>未做</b>。界面仍是旧措辞（「评审」「机构」等）；立场化改写与按身份分层用词尚未落地</td></tr>',
                      '<tr><td>文本重写</td><td>主流程已完成：多源指令、双阶段名、双任务名、报告署名、终局三段署名。<b>入局链（标题页/捏人页）的文案仍是初版</b></td></tr>')
    p.write_text(src, encoding="utf-8")
    print("guide updated")
else:
    print("ANCHOR NOT FOUND")
