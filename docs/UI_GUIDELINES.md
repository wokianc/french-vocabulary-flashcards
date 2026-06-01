# docs/UI_GUIDELINES.md

## 2026-05-14 Mobile Flashcard Override

- Learning flashcards use a dark gender-themed card surface: masculine = blue, feminine = pink, mixed = blue/pink dark gradient.
- The French word and French example text are white. Word/example translations use the gender theme accent and are visually quieter.
- The top bilingual translation under the French word is concatenated with a plain space and no divider.
- First-page concept and top translation areas use internal scrollbars and vertically center short content.
- Image dots are allowed only inside the image block as vertical image navigation. They are not page indicator dots between First Page and Second Page.

用途：防止 Codex 自由设计 UI。

## 全局风格

- 关键词：Premium、Compact、Calm、Focused、Luxury navy、Warm gold accent。
- 禁止：neon、confetti、mascot、cartoon、animated background、random gradient、厚边框、过度阴影。
- 不要把手绘矩形当真实边框。
- 状态必须完整：empty/loading/success/error/disabled/retry。

## Mobile 视觉规则

颜色 token：

```text
AppBackgroundNavy      #071A2E
DeepNavySurface        #0B223A
NavySurfaceLight       #102B47
ChampagneGold          #C9A45C
WarmGoldSoft           #E7D3A0
WarmWhite              #FFF9EE
TextPrimaryDark        #102033
TextPrimaryLight       #F8FAFC
TextSecondary          #667085
SoftMasculineBlue      #D7ECFF
SoftFemininePink       #FFE0EA
DangerSoft             #FDE2E2
SuccessSoft            #DFF7E8
DisabledGrey           #B8C0CC
```

- `gender=m`：soft blue card background。
- `gender=f`：soft pink card background。
- `gender=mf`：柔和蓝粉左右混合，不要硬切半屏。
- French word：30-36sp；translation：20-24sp；examples：15-21sp。
- 水平 padding 14-18dp；section gap 8-12dp；大 gap 默认不超过 16dp。
- Familiarity buttons 两行：1-5 / 6-10，固定底部区域。
- 无 page indicator dots；无点击 10 确认弹窗；无 TTS。

## Mobile 手势优先级

```text
1. Familiarity button tap
2. Audio button tap
3. Long-press French word
4. Image block vertical swipe
5. Previous-card long-press-down gesture in non-image area
6. Horizontal page swipe
7. Element tap reveal/hide
```

长按不能触发 tap；swipe 不能触发 tap；audio tap 不能切换父元素隐藏状态。

## Web/Admin 视觉规则

颜色 token：

```text
Navy900      #071A2E
Navy800      #0B223A
Navy700      #102B47
Gold500      #C9A45C
Gold200      #E7D3A0
Surface      #FFF9EE
SurfaceAlt   #F7F2E8
TextDark     #102033
TextMuted    #667085
Error        #B42318
Warning      #B54708
Success      #027A48
BorderSubtle #E4E7EC
```

布局：

```text
Left sidebar: Dashboard / Import Library / Import Plans / Validation / Users / Devices / Settings / Logs
Top status: Server status, LAN URL, Library version, Last build time
Main: dense clear workspace
```

- 表格要清晰、可排序/过滤/定位错误。
- Drag-and-drop 要像管理工具，不像游戏。
- 不做黑色酷炫 dashboard。

## 可访问性

- Touch target 至少 44dp。
- Icon buttons 有语义 label。
- 颜色不能作为唯一信息。
- Web 复杂控件保留键盘和焦点路径。
