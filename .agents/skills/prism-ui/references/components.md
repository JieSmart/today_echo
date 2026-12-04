# Prism UI 组件索引

基线：[Prism UI 0.1.2 · `6c47901`](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/pubspec.yaml)，对应 [FlClash 的 `plugins/prism_ui` 子模块配置](https://github.com/chen08209/FlClash/blob/main/.gitmodules)。

按组件名查找下表，再阅读对应页面。每个页面注明导入路径、固定版本的源码、关键用法和限制。公开组件均单独成页，另涵盖常用的配置、路由、作用域和图标类型。以 `_` 开头的私有实现不单列。

查询接入和验证示例见 [快速上手](quick-start.md)。文档中的短示例是组件接线片段，变量由宿主提供。完整可运行示例在快速上手页。

| 常见任务 | 入口 |
| --- | --- |
| 应用接入、明暗主题和响应式 | [PrismApp](navigation/prism-app.md)、[ViewScope](foundation/view-scope.md)、[ThemeData](foundation/theme-data.md)、[UiLocalizations](foundation/ui-localizations.md) |
| 输入、选择与列表 | [SearchField](controls/search-field.md)、[Switch](controls/switch.md)、[PrismListView](lists/prism-list-view.md) |
| 导航与浮层 | [NavigationSidebar](navigation/navigation-sidebar.md)、[NavigationDock](navigation/navigation-dock.md)、[showSheet](navigation/show-sheet.md)、[PopupMenu](navigation/popup-menu.md) |
| 液态玻璃与图标 | [LiquidGlass](foundation/liquid-glass.md)、[LiquidGlassHost](foundation/liquid-glass-host.md)、[GlyphIcon](foundation/glyph-icon.md) |

## 应用、导航与弹层（115）

| 条目 | 用途 |
| --- | --- |
| [ActionEdgeGap](navigation/action-edge-gap.md) | 在应用栏动作尾部生成符合所选边缘策略的空白。 |
| [AlertActions](navigation/alert-actions.md) | 将弹窗操作按钮按主操作和危险操作规则排版。 |
| [AlertDialog](navigation/alert-dialog.md) | 构建符合系统弹窗布局的标题、滚动内容和操作按钮。 |
| [AlertHostRoute](navigation/alert-host-route.md) | 标记可作为 AlertDialog 宿主的 ModalRoute 类型。 |
| [AlertMotionRouteMixin](navigation/alert-motion-route-mixin.md) | 为 PopupRoute 提供弹窗缩放转场和玻璃遮罩动画。 |
| [AlertScaleOrigin](navigation/alert-scale-origin.md) | 定义根据上下文和弹窗尺寸计算缩放起点的函数类型。 |
| [AnchoredPopupRoute](navigation/anchored-popup-route.md) | 创建附着于控件或指针点的 popup route，负责定位、变形和关闭层。 |
| [AppBar](navigation/app-bar.md) | 绘制无独立表面的页面或 sheet 顶部导航工具栏。 |
| [AppBarActionButton](navigation/app-bar-action-button.md) | 以应用栏图标按钮呈现 IconButtonData，并在异步动作期间显示活动指示器。 |
| [AppBarActionEdge](navigation/app-bar-action-edge.md) | 描述应用栏动作靠图标边缘或容器边缘的间距策略。 |
| [appBarActionInset](navigation/app-bar-action-inset.md) | 返回应用栏填充按钮距离栏边缘的布局 inset。 |
| [AppBarClearance](navigation/app-bar-clearance.md) | 将正文内容向下放到应用栏之后并移除重复顶部安全区。 |
| [appBarLeadingWidth](navigation/app-bar-leading-width.md) | 根据紧凑布局计算应用栏前导区域宽度。 |
| [BackLayerScope](navigation/back-layer-scope.md) | 使用当前路由的 LocalHistoryEntry 将返回动作变成局部后退操作。 |
| [BannerHost](navigation/banner-host.md) | 包裹页面并承载应用内短暂通知横幅。 |
| [BannerHostState](navigation/banner-host-state.md) | 提供显示 banner 的命令式接口。 |
| [BannerLevel](navigation/banner-level.md) | 表达 banner 的信息、成功、警告或错误级别并提供相应展示时长和颜色。 |
| [BarItemsMotion](navigation/bar-items-motion.md) | 描述路由转场期间栏项目的抬升、移动、显示和跟随进度。 |
| [BaseNavigator](navigation/base-navigator.md) | 根据移动或桌面视图选择页面路由并推入新页面。 |
| [bottomSheetRadiusOf](navigation/bottom-sheet-radius-of.md) | 从当前 MediaQuery 显示圆角计算底部 sheet 的静止圆角。 |
| [CardPageRoute](navigation/card-page-route.md) | 创建 Prism 卡片推入路由，适合移动视图和默认应用页面导航。 |
| [CardRouteMixin](navigation/card-route-mixin.md) | 将 ModalRoute 转换为 Prism 卡片式推入和返回动效。 |
| [CaretPopupLayout](navigation/caret-popup-layout.md) | 根据插入点矩形和安全边距测量并定位编辑器弹出菜单。 |
| [CloseContainerActionCallback](navigation/close-container-action-callback.md) | 定义以可选具名返回值关闭 OpenContainer 页面的方法类型。 |
| [CloseContainerBuilder](navigation/close-container-builder.md) | 定义关闭态内容构建器及打开动作回调。 |
| [ClosedCallback](navigation/closed-callback.md) | 定义页面关闭后接收非空类型数据的回调类型。 |
| [ContextMenuRegion](navigation/context-menu-region.md) | 为一块内容添加触屏长按、鼠标右键和键盘菜单键上下文菜单。 |
| [displayRadiusOf](navigation/display-radius-of.md) | 读取平台报告的屏幕圆角，未提供时返回直角。 |
| [dockShadows](navigation/dock-shadows.md) | 根据配色亮度生成浮动 dock 使用的柔和阴影。 |
| [EditMenuRoute](navigation/edit-menu-route.md) | 为文本选择区域打开胶囊式编辑菜单及其展开卡片。 |
| [ElasticButton](navigation/elastic-button.md) | 让按钮自身的按压状态由祖先 ElasticPress 统一绘制。 |
| [ElasticHover](navigation/elastic-hover.md) | 将鼠标进入和离开事件传给祖先 ElasticPress 的悬停弹簧。 |
| [ElasticPress](navigation/elastic-press.md) | 为控件提供按压膨胀、拖动拉伸、释放回弹和悬停反馈。 |
| [ElasticPressHandle](navigation/elastic-press-handle.md) | 以全局坐标驱动 ElasticPress 的按压、拖动、释放和悬停状态。 |
| [ExtendProps](navigation/extend-props.md) | 配置 `showExtend` 在移动布局中是否强制使用全屏页面。 |
| [FadePageRoute](navigation/fade-page-route.md) | 创建带淡入淡出和拖动返回能力的页面路由。 |
| [FloatingFootBar](navigation/floating-foot-bar.md) | 将浮动操作栏叠在正文底部，并为滚动内容增加避让空间。 |
| [FloatingHeader](navigation/floating-header.md) | 在可滚动内容上铺设渐隐表面，让滚过的内容逐渐显露。 |
| [FloatingHeaderBody](navigation/floating-header-body.md) | 叠放渐隐浮动头部、可滚动正文和可选固定 footer。 |
| [FloatingNavigationBar](navigation/floating-navigation-bar.md) | 展示带弹性选择镜片的浮动目的地栏，并支持拖动选择。 |
| [floatingSheetRadius](navigation/floating-sheet-radius.md) | 根据显示圆角和浮动进度计算 sheet 四角半径。 |
| [FormSheetRoute](navigation/form-sheet-route.md) | 创建宽屏居中表单卡片 route，并支持弹窗式进出动画。 |
| [formSheetShape](navigation/form-sheet-shape.md) | 提供宽屏表单 sheet 使用的圆角形状。 |
| [genActions](navigation/gen-actions.md) | 在应用栏动作列表间插入指定边缘策略的间隔控件。 |
| [HomeRoute](navigation/home-route.md) | 创建作为卡片路由栈起点的页面路由。 |
| [isCompactBar](navigation/is-compact-bar.md) | 判断应用栏是否采用紧凑模式。 |
| [isMeasuringAtRest](navigation/is-measuring-at-rest.md) | 指示当前同步调用是否处于静止状态测量上下文。 |
| [isRouteArriving](navigation/is-route-arriving.md) | 检查当前页面或承载它的 sheet 是否仍在进入或处于 offstage。 |
| [isSheetPage](navigation/is-sheet-page.md) | 判断当前上下文是否位于 SheetPagesNavigator 页面中。 |
| [kTabScrollDuration](navigation/k-tab-scroll-duration.md) | 标签页索引切换使用的默认动画时长。 |
| [measureAtRest](navigation/measure-at-rest.md) | 在同步执行闭包期间让卡片转场测量按静止状态计算。 |
| [ModalSideSheetRoute](navigation/modal-side-sheet-route.md) | 侧边弹出路由，支持拖动返回、点遮罩关闭和无障碍遮罩语义。 |
| [NavigationBar](navigation/navigation-bar.md) | 为窗口标签提供固定高度的底部导航栏。 |
| [NavigationDestination](navigation/navigation-destination.md) | 提供底部导航栏目的图标和可见标签。 |
| [NavigationDock](navigation/navigation-dock.md) | 将浮动导航栏安置在页面底部并提供阴影区、底部安全间距和触控扩展。 |
| [NavigationDockDestination](navigation/navigation-dock-destination.md) | 描述浮动导航 dock 的 glyph 和标签。 |
| [NavigationSidebar](navigation/navigation-sidebar.md) | 构建可收缩为图标条或展开为标签列表的侧栏导航。 |
| [NavigatorResizable](navigation/navigator-resizable.md) | 让 Navigator 的外框随当前路由页面内容尺寸变化。 |
| [NestedPagedSheet](navigation/nested-paged-sheet.md) | 在当前 sheet 中嵌入拥有自己页面栈的分页流程。 |
| [nestedPagedSheetProps](navigation/nested-paged-sheet-props.md) | 为嵌套分页 sheet 提供透明背景的预设 SheetProps。 |
| [OpenContainer](navigation/open-container.md) | 将列表或卡片入口与其详情页连接，并可在两种页面间执行共享容器动画。 |
| [OpenContainerBuilder](navigation/open-container-builder.md) | 定义打开页构建器及其具名返回值关闭回调。 |
| [OpenContainerTransition](navigation/open-container-transition.md) | 选择 OpenContainer 的普通推入或共享容器缩放转场。 |
| [PagedSheet](navigation/paged-sheet.md) | 将子 Navigator 包装成带表面、裁切和内容自适应尺寸的分页 sheet。 |
| [PagedSheetRoute](navigation/paged-sheet-route.md) | 在 sheet 内创建可随当前页面内容调整尺寸的页面路由。 |
| [PopGuard](navigation/pop-guard.md) | 在系统返回或路由 pop 前运行异步条件判断，并可执行成功回调。 |
| [PopupAnchor](navigation/popup-anchor.md) | 从可按压目标打开锚定 popup，并将手指移动延续到菜单项目。 |
| [PopupAnchorResolver](navigation/popup-anchor-resolver.md) | 定义返回 popup 锚点矩形的延迟解析回调。 |
| [PopupMenu](navigation/popup-menu.md) | 呈现支持分组、勾选、子菜单和滚动的 popup 菜单。 |
| [PopupMenuCard](navigation/popup-menu-card.md) | 绘制带动画裁切、表面和玻璃效果的菜单卡片。 |
| [PopupMenuItem](navigation/popup-menu-item.md) | 描述 popup 菜单中的动作、勾选项或子菜单项目。 |
| [PopupMenuSection](navigation/popup-menu-section.md) | 为菜单项提供可选标题并分隔逻辑分组。 |
| [PopupOpen](navigation/popup-open.md) | 定义无参数打开锚定 popup 的回调类型。 |
| [PopupPlacement](navigation/popup-placement.md) | 选择 popup 相对锚点末端、起始端或指定点的布局位置。 |
| [PopupValueText](navigation/popup-value-text.md) | 以模糊淡入和尺寸动画更新单行按钮文字。 |
| [PrismApp](navigation/prism-app.md) | 提供 Prism UI 所需的应用主题、路由、文字比例和全局交互环境。 |
| [PrismScaffold](navigation/prism-scaffold.md) | 为页面或 sheet 将应用栏、正文、头部和底部栏按 Prism 布局组合。 |
| [recededRect](navigation/receded-rect.md) | 根据覆盖进度计算被卡片路由退让后的页面矩形。 |
| [ResizableNavigatorRouteMixin](navigation/resizable-navigator-route-mixin.md) | 为拖动返回路由添加尺寸报告和页面尺寸过渡支持。 |
| [rootNavigatorKey](navigation/root-navigator-key.md) | 包级默认根 NavigatorState 键。 |
| [RootPage](navigation/root-page.md) | 创建不自行过渡的 Navigator 首页面，由后续卡片路由驱动其退让效果。 |
| [routesCarrying](navigation/routes-carrying.md) | 遍历当前页面及承载它的 sheet 路由。 |
| [ScaffoldBar](navigation/scaffold-bar.md) | 在应用栏内容外层放置监听重建、顶部浮层和加载指示条。 |
| [ScaffoldSurface](navigation/scaffold-surface.md) | 从当前 sheet 环境概括页面表面类型及紧凑布局属性。 |
| [separatedBy](navigation/separated-by.md) | 惰性地在相邻控件之间插入分隔控件。 |
| [SheetCornersScope](navigation/sheet-corners-scope.md) | 在子树中共享动态 sheet 圆角监听器。 |
| [sheetCoverOf](navigation/sheet-cover-of.md) | 获取覆盖当前页面的 sheet 进入动画。 |
| [SheetCoverRouteMixin](navigation/sheet-cover-route-mixin.md) | 将进入 sheet 的转场动画传给被覆盖的 route。 |
| [SheetDragHandle](navigation/sheet-drag-handle.md) | 绘制底部 sheet 顶端的拖动把手。 |
| [sheetFloatInset](navigation/sheet-float-inset.md) | 浮动 sheet 与可用显示边界之间的设计间距常量。 |
| [sheetNavigatorOf](navigation/sheet-navigator-of.md) | 查找 sheet 外层负责呈现该 sheet 的 Navigator。 |
| [SheetOverhangLift](navigation/sheet-overhang-lift.md) | 将子项向上平移以避开拖到最短 detent 以下的 sheet 悬垂区。 |
| [SheetPagesNavigator](navigation/sheet-pages-navigator.md) | 标识只承载某个 sheet 内部页面的嵌套 Navigator。 |
| [SheetProps](navigation/sheet-props.md) | 配置 sheet 背景色和可拖动高度档位。 |
| [SheetToolBar](navigation/sheet-tool-bar.md) | 将拖动把手占位与应用栏组合为固定高度的 sheet 顶栏。 |
| [SheetType](navigation/sheet-type.md) | 标识页面、底部、侧边或表单 sheet 的布局类型。 |
| [showExtend](navigation/show-extend.md) | 按视图空间将扩展流程呈现为全屏页面或桌面侧边 sheet。 |
| [showFloatingDialog](navigation/show-floating-dialog.md) | 显示浮动 Prism 弹窗并返回其 pop 结果。 |
| [showFormSheet](navigation/show-form-sheet.md) | 在移动设备以底部 sheet、宽屏以居中表单卡片打开编辑流程。 |
| [showInSheet](navigation/show-in-sheet.md) | 在当前 sheet 内推入一页，其他上下文则打开新的 sheet。 |
| [showModalSideSheet](navigation/show-modal-side-sheet.md) | 推入一个可返回结果的模态侧边 sheet。 |
| [showSheet](navigation/show-sheet.md) | 按移动或桌面视图打开自适应内容 sheet。 |
| [showSnapSheet](navigation/show-snap-sheet.md) | 打开可拖动的自适应 sheet，并在视图跨越移动断点时换形重开。 |
| [SidebarDestination](navigation/sidebar-destination.md) | 描述侧栏条目的 glyph 与文字标签。 |
| [SideSheet](navigation/side-sheet.md) | 绘制侧边 sheet 表面并调用 builder 构建内容。 |
| [SnapSheetBuilder](navigation/snap-sheet-builder.md) | 定义 snap sheet 内容构建函数及可选联动滚动控制器。 |
| [snapSheetDetents](navigation/snap-sheet-detents.md) | 提供默认的两个 snap sheet 高度比例档位。 |
| [SnapSheetRoute](navigation/snap-sheet-route.md) | 构造可拖拽、可叠放且支持内容滚动联动的弹出 sheet 路由。 |
| [stackedSheetPeek](navigation/stacked-sheet-peek.md) | 叠放 sheet 下层露出的设计预览高度常量。 |
| [stackedSheetScale](navigation/stacked-sheet-scale.md) | 叠放 sheet 下层卡片的设计缩放常量。 |
| [TabBarView](navigation/tab-bar-view.md) | 用可滑动分页视图呈现受 TabController 控制的标签页面。 |
| [TabController](navigation/tab-controller.md) | 管理标签页数量、当前索引以及页面滑动动画。 |
| [unrecededRect](navigation/unreceded-rect.md) | 根据覆盖进度将退让页面矩形反推回原始坐标。 |
| [whenRouteSettled](navigation/when-route-settled.md) | 等待当前页面以及包住它的 sheet 路由全部停止转场。 |
| [whenRouteUncovered](navigation/when-route-uncovered.md) | 等待当前路由在上层路由弹出后停止移动。 |

## 按钮、输入与文字（52）

| 条目 | 用途 |
| --- | --- |
| [ButtonLayerBuilder](controls/button-layer-builder.md) | 为按钮内容构造按 WidgetState 变化的背景层。 |
| [ButtonStyle](controls/button-style.md) | 描述 Prism 按钮的状态颜色、布局、形状和反馈策略。 |
| [ButtonTheme](controls/button-theme.md) | 通过继承主题为后代 Prism 按钮提供样式。 |
| [ButtonThemeData](controls/button-theme-data.md) | 分别保存图标、文字、填充和描边按钮的默认样式。 |
| [Checkbox](controls/checkbox.md) | 绘制支持选中、未选中和混合状态的复选框。 |
| [Chip](controls/chip.md) | 显示可选、可操作或可删除的胶囊标签。 |
| [chipLabelWidth](controls/chip-label-width.md) | 测量与芯片标签相同字体的单行文字宽度。 |
| [EmojiFont](controls/emoji-font.md) | 为子树中匹配指定模式的 Emoji 文本切换字体。 |
| [EmojiText](controls/emoji-text.md) | 按继承的 Emoji 字体渲染字符串，并支持宽度测量。 |
| [FilledButton](controls/filled-button.md) | 提供主操作使用的实色填充按钮。 |
| [FilledInputTheme](controls/filled-input-theme.md) | 为独立输入框设置填充表面和聚焦边框。 |
| [HoverTooltip](controls/hover-tooltip.md) | 只对悬停指针呈现提示的包装控件。 |
| [IconButton](controls/icon-button.md) | 提供带按压色调反馈的图标操作按钮。 |
| [InputBorder](controls/input-border.md) | 为 Prism 输入装饰定义形状边框契约。 |
| [InputCounterWidgetBuilder](controls/input-counter-widget-builder.md) | 为输入框长度计数位置构造自定义计数器。 |
| [InputDecoration](controls/input-decoration.md) | 配置输入框提示、图标、填色、错误说明、计数和边框。 |
| [InputDecorationTheme](controls/input-decoration-theme.md) | 通过继承作用域向后代输入装饰提供默认值。 |
| [InputDecorationThemeData](controls/input-decoration-theme-data.md) | 保存输入装饰在未显式指定时采用的默认布局和状态边框。 |
| [InputDecorator](controls/input-decorator.md) | 独立布局输入内容周围的边框、图标、提示、错误和计数。 |
| [InputDialog](controls/input-dialog.md) | 显示有校验、重置和提交操作的输入对话框。 |
| [isDesktopPlatform](controls/is-desktop-platform.md) | 判断当前 Flutter 目标平台是否为桌面指针平台。 |
| [MetaChip](controls/meta-chip.md) | 显示非交互的次级元数据小标签。 |
| [MoreActionButton](controls/more-action-button.md) | 提供带前进提示的行式“更多”操作入口。 |
| [NoInputBorder](controls/no-input-border.md) | 表示不绘制描边且不保留边框尺寸的输入边框。 |
| [OutlinedButton](controls/outlined-button.md) | 提供主题描边的次级操作按钮。 |
| [SearchField](controls/search-field.md) | 提供带清除操作和搜索键盘动作的单行搜索框。 |
| [SecretTextFormField](controls/secret-text-form-field.md) | 提供带显示/隐藏切换和表单验证的密码输入框。 |
| [SegmentedControl](controls/segmented-control.md) | 以等宽分段方式在有限选项中选择一个值。 |
| [SelectableText](controls/selectable-text.md) | 提供只读、可复制选择的纯文本或富文本。 |
| [SelectionArea](controls/selection-area.md) | 允许用户跨越子树中的多个文本组件选择文字。 |
| [SelectionBadge](controls/selection-badge.md) | 在圆形色块中显示选中或自定义字形。 |
| [SelectionCheck](controls/selection-check.md) | 显示主题主色的标准选中勾号。 |
| [sheetSearchMinItemCount](controls/sheet-search-min-item-count.md) | 给出搜索字段用于列表筛选的建议最小条目数。 |
| [Slider](controls/slider.md) | 在数值区间内通过拖动、点击或方向键调整数值。 |
| [SliderShape](controls/slider-shape.md) | 为 Prism 滑块定义尺寸、拇指内缩和绘制接口。 |
| [Switch](controls/switch.md) | 提供可点击、可拖动且带动画反馈的双态开关。 |
| [TextButton](controls/text-button.md) | 提供透明底色的文字操作按钮。 |
| [TextField](controls/text-field.md) | 提供 Prism 外观、平台选择菜单和放大镜的可编辑文本输入。 |
| [TextFormField](controls/text-form-field.md) | 将 Prism 文本输入集成到 Flutter FormField 校验与保存流程。 |
| [TextLoupe](controls/text-loupe.md) | 绘制并跟随文本光标位置的 iOS 风格放大镜。 |
| [textLoupeConfiguration](controls/text-loupe-configuration.md) | 提供 Prism 触控平台的文字放大镜配置。 |
| [textSelectionColorOf](controls/text-selection-color-of.md) | 从颜色方案计算选中文本背景色。 |
| [textSelectionControlsFor](controls/text-selection-controls-for.md) | 按目标平台返回 Prism 文字选择手柄控制器。 |
| [TextSelectionMenu](controls/text-selection-menu.md) | 将编辑或区域选择命令呈现为 Prism 的触控编辑菜单或桌面弹出菜单。 |
| [TonalButton](controls/tonal-button.md) | 在抬高表面上呈现带标签和可选图标的次级填充操作。 |
| [TonalButtonGroup](controls/tonal-button-group.md) | 将多个按钮组合到同一填充胶囊背景中，并提供组内悬停指示。 |
| [TonalButtonSize](controls/tonal-button-size.md) | 定义成组圆形按钮的尺寸预设。 |
| [TonalButtonTheme](controls/tonal-button-theme.md) | 为子树内的 Prism 按钮配置填充、玻璃效果和尺寸。 |
| [TonalChip](controls/tonal-chip.md) | 使用调用方指定颜色呈现紧凑的色调标签。 |
| [Tooltip](controls/tooltip.md) | 在指针悬停或触发手势时显示短文本提示。 |
| [TooltipLabel](controls/tooltip-label.md) | 对可能省略的标签在完整文字提示中显示全文。 |
| [TooltipText](controls/tooltip-text.md) | 文本被最大行数截断时，长按显示其完整字符串。 |

## 列表、布局与反馈（98）

| 条目 | 用途 |
| --- | --- |
| [ActivateBox](lists/activate-box.md) | 用布尔值控制子树是否接收指针事件。 |
| [ActivityIndicator](lists/activity-indicator.md) | 显示与图标尺寸一致的循环加载弧线或页面加载插画。 |
| [ActivityPresence](lists/activity-presence.md) | 向页面级加载指示器传递切换动画进度。 |
| [AnimatedEntries](lists/animated-entries.md) | 对一组按键标识的子组件播放增删过渡。 |
| [AnimatedVisibility](lists/animated-visibility.md) | 同步过渡导航区域的透明度、位置和布局占位。 |
| [BarItemGlyph](lists/bar-item-glyph.md) | 为匹配栏位的图标播放原位缩放和淡化过渡。 |
| [BarItemPresence](lists/bar-item-presence.md) | 让栏位内容随 Prism 卡片路由过渡保留占位并进入浮层。 |
| [BaseScrollBehavior](lists/base-scroll-behavior.md) | 统一拖拽设备、平台滚动条和过滚效果。 |
| [Card](lists/card.md) | 为卡片或分组行提供可按压表面、状态样式与子树主题。 |
| [CardSurface](lists/card-surface.md) | 将形状、交互状态和点击目标合成一个低层单子组件表面。 |
| [CollapsibleGroup](lists/collapsible-group.md) | 描述一个折叠分组的标识、标题、条目数量和标题附加内容。 |
| [CollapsibleHeader](lists/collapsible-header.md) | 显示分组标题、计数和随展开进度转动的箭头。 |
| [commonCardIconSize](lists/common-card-icon-size.md) | 提供 Card 向子树传递的默认图标尺寸。 |
| [commonProxyDecorator](lists/common-proxy-decorator.md) | 为拖出的排序项提供抬升进度和轻微放大效果。 |
| [DecorationListItem](lists/decoration-list-item.md) | 将 ListRow、Card、圆角、分隔线和排序尾部组合成标准装饰列表行。 |
| [DetailButton](lists/detail-button.md) | 在固定的最小交互区域中布置带提示的尾部图标按钮。 |
| [DisabledMask](lists/disabled-mask.md) | 通过灰度滤镜表现子树的禁用外观。 |
| [DisclosureIndicator](lists/disclosure-indicator.md) | 提供与排序把手等宽的行尾进入箭头。 |
| [Divider](lists/divider.md) | 在指定的纵向占位中绘制居中的水平分隔线。 |
| [EmptyIllustration](lists/empty-illustration.md) | 绘制带随机几何形状、强调标记和图标的空状态插画。 |
| [EntryTransition](lists/entry-transition.md) | 让单个列表条目从顶部展开或收拢并改变透明度。 |
| [EntryTransitions](lists/entry-transitions.md) | 按键管理条目的进入、退出和分组位置。 |
| [ExpandIcon](lists/expand-icon.md) | 随展开状态旋转实心向下箭头。 |
| [ExtentEstimationProvider](lists/extent-estimation-provider.md) | 定义按条目索引和横向尺寸估算行高的回调类型。 |
| [FadeBox](lists/fade-box.md) | 在共享位置淡入新子组件并淡出旧子组件。 |
| [FadeScaleBox](lists/fade-scale-box.md) | 在子组件替换时同时过渡透明度与缩放比例。 |
| [FadeScaleEnterBox](lists/fade-scale-enter-box.md) | 在子树首次挂载时播放一次淡入和缩放。 |
| [FadeScaleEnterTransition](lists/fade-scale-enter-transition.md) | 用外部动画将子组件淡入并从七成尺寸放大到原尺寸。 |
| [FadeSlideEnterTransition](lists/fade-slide-enter-transition.md) | 用外部动画驱动子组件淡入并滑到布局位置。 |
| [FadeThroughBox](lists/fade-through-box.md) | 让旧内容先退场，再淡入并略微放大新内容。 |
| [FadeThroughTransition](lists/fade-through-transition.md) | 将离场淡出和延迟入场淡入组合为一项页面过渡。 |
| [FloatingScrollbar](lists/floating-scrollbar.md) | 在滚动条旁显示随拇指位置移动的内容提示胶囊。 |
| [FollowEndScrollPhysics](lists/follow-end-scroll-physics.md) | 在列表跟随末尾时把新增内容的视口位置留在末端。 |
| [generateAnimatedSection](lists/generate-animated-section.md) | 生成包含分组增删动画的列表区段。 |
| [generateGroup](lists/generate-group.md) | 将一组行垂直排列并为每行提供分组位置信息。 |
| [generateSection](lists/generate-section.md) | 生成带标题、分组行、操作按钮和尾注的普通列表区段。 |
| [generateSliverSection](lists/generate-sliver-section.md) | 生成只构建可视行的列表区段 sliver。 |
| [HiddenBarScrollBehavior](lists/hidden-bar-scroll-behavior.md) | 在基础滚动策略上强制隐藏滚动条。 |
| [Illustration](lists/illustration.md) | 定义空状态插画使用的图形和错误色状态。 |
| [Info](lists/info.md) | 封装卡片信息标题的文本与可选图标。 |
| [InfoHeader](lists/info-header.md) | 布置卡片标题、可选图标和末端操作区。 |
| [initialPixelsFromTop](lists/initial-pixels-from-top.md) | 将从阅读顶部开始的偏移转换为当前滚动方向的初始像素。 |
| [InitialPixelsInRange](lists/initial-pixels-in-range.md) | 首次应用内容尺寸时把初始像素校正到滚动范围内。 |
| [isTouchPlatform](lists/is-touch-platform.md) | 判断目标平台是否按触摸平台处理滚动条策略。 |
| [keepLeaving](lists/keep-leaving.md) | 将退出中的旧条目合并进新顺序供过渡渲染。 |
| [KeyedAnimatedList](lists/keyed-animated-list.md) | 逐行惰性构建列表，并按键为增删和移位播放动画。 |
| [LinearProgressIndicator](lists/linear-progress-indicator.md) | 绘制有确定进度或循环运行中的胶囊形进度条。 |
| [LineChart](lists/line-chart.md) | 将一段数值样本绘制为平滑曲线和低透明度面积图。 |
| [ListController](lists/list-controller.md) | 通过索引和对齐值跳转到惰性列表条目。 |
| [ListFooter](lists/list-footer.md) | 在区段末尾显示一行说明文字。 |
| [ListHeader](lists/list-header.md) | 渲染列表区段的标题、说明、尾部内容和操作按钮。 |
| [listItemRadiusOf](lists/list-item-radius-of.md) | 将列表条目的位置转换成首尾圆角配置。 |
| [ListRow](lists/list-row.md) | 提供前置、标题、副标题和尾部插槽的纯布局列表行。 |
| [ListRowAlignment](lists/list-row-alignment.md) | 指定列表行中前后侧内容的垂直对齐方式。 |
| [ListSectionGap](lists/list-section-gap.md) | 提供没有标题的列表区段顶部间距。 |
| [LoadingBar](lists/loading-bar.md) | 在页面顶栏下方绘制不占布局空间的循环加载条。 |
| [Measure](lists/measure.md) | 按指定文本缩放因子缓存文本尺寸和常用排版高度。 |
| [MeasureScope](lists/measure-scope.md) | 将共享的 `Measure` 实例放入继承作用域供列表布局读取。 |
| [MemoBuilder](lists/memo-builder.md) | 在输入逐项相等时保留已构建的组件。 |
| [NextClampingScrollPhysics](lists/next-clamping-scroll-physics.md) | 提供不叠加惯性且在边界停止的夹紧滚动物理。 |
| [NullStatus](lists/null-status.md) | 显示带插画、标题、说明和操作的空状态页面。 |
| [NullStatusSwitcher](lists/null-status-switcher.md) | 在首屏加载、空数据、无搜索结果和实际内容之间平滑切换。 |
| [PageTransitionSwitcher](lists/page-transition-switcher.md) | 用两条动画连接子组件的进入、离开和反向返回。 |
| [PageTransitionSwitcherLayoutBuilder](lists/page-transition-switcher-layout-builder.md) | 定义如何排列当前与仍在退出的过渡组件。 |
| [PageTransitionSwitcherTransitionBuilder](lists/page-transition-switcher-transition-builder.md) | 定义一个子组件如何绑定主要和次要过渡动画。 |
| [PressLook](lists/press-look.md) | 选择表面按住时的视觉效果。 |
| [PrismListView](lists/prism-list-view.md) | 将 `SliverPrismList` 包装成可直接使用的滚动视图。 |
| [PrismReorderableListView](lists/prism-reorderable-list-view.md) | 提供带可选头尾内容的可拖拽重排滚动视图。 |
| [RenderCardSurface](lists/render-card-surface.md) | 实现卡片表面的布局、绘制、命中测试和按钮语义。 |
| [ReorderDragStartListener](lists/reorder-drag-start-listener.md) | 让列表行从指针按下位置启动垂直重排手势。 |
| [resizedTableColumns](lists/resized-table-columns.md) | 根据边界拖动增量生成下一组表格列宽度覆盖。 |
| [Scrollbar](lists/scrollbar.md) | 提供带悬停强调和精细拖动提示的 Prism 滚动条。 |
| [ScrollToEndBox](lists/scroll-to-end-box.md) | 监听滚动方向和结束事件以维护跟随列表末尾的状态。 |
| [ScrubbableScrollPosition](lists/scrubbable-scroll-position.md) | 为滚动位置添加是否正在滚动条精细拖动的状态位。 |
| [SelectedDecorationListItem](lists/selected-decoration-list-item.md) | 在标准装饰行尾部提供圆形选择框并分派编辑或普通点击。 |
| [SheetScrollController](lists/sheet-scroll-controller.md) | 为底部面板滚动控制器暴露面板是否已完全打开的监听值。 |
| [ShowBarScrollBehavior](lists/show-bar-scroll-behavior.md) | 在基础滚动策略上强制显示滚动条。 |
| [SkeletonPill](lists/skeleton-pill.md) | 绘制指定尺寸并与其他占位同步呼吸的骨架胶囊。 |
| [SkeletonText](lists/skeleton-text.md) | 以真实文字高度为占位绘制一条脉冲骨架条。 |
| [SkipTraversalFocusNode](lists/skip-traversal-focus-node.md) | 将指定焦点节点移出常规焦点遍历路径。 |
| [SliverCollapsibleGroups](lists/sliver-collapsible-groups.md) | 在一个惰性 sliver 列表中显示多个可独立折叠的分组。 |
| [SliverCollapsibleSection](lists/sliver-collapsible-section.md) | 在 sliver 滚动视图中显示一个带标题和计数的折叠列表区段。 |
| [SliverPrismList](lists/sliver-prism-list.md) | 以估算行高支持远距离跳转的惰性列表 sliver。 |
| [SliverPrismReorderableList](lists/sliver-prism-reorderable-list.md) | 为可拖拽重排列表接入远跳估算的 sliver。 |
| [SortableItem](lists/sortable-item.md) | 为列表行提供排序上下文和可拖拽入口。 |
| [SortableItemData](lists/sortable-item-data.md) | 描述排序行下标和当前排序状态的记录类型。 |
| [SortableTrailing](lists/sortable-trailing.md) | 在普通尾部内容和排序把手之间播放宽度、位置和缩放过渡。 |
| [SortHandle](lists/sort-handle.md) | 提供指针、键盘和遥控器都可用的排序把手。 |
| [SortModeScope](lists/sort-mode-scope.md) | 向一段子树广播当前是否处于排序模式。 |
| [SuperSliverList](lists/super-sliver-list.md) | 使用行高估算和索引管理提升远跳性能的基础 sliver。 |
| [TableCells](lists/table-cells.md) | 按计算好的列宽布置一行表格单元格。 |
| [TableColumn](lists/table-column.md) | 描述表格列的标识、标题、宽度策略和对齐方式。 |
| [tableColumnMinWidth](lists/table-column-min-width.md) | 定义表格列在调整和收缩时的最小宽度。 |
| [TableColumnResizer](lists/table-column-resizer.md) | 在表格上覆盖可拖动和双击重置的列边界手柄。 |
| [tableColumnWidths](lists/table-column-widths.md) | 根据固定宽度、弹性权重和临时覆盖计算各列宽度。 |
| [UnfoldEntryTransition](lists/unfold-entry-transition.md) | 按分组内的可见位置错开各行滑入和淡入的时机。 |
| [WidthBuilder](lists/width-builder.md) | 按最大可用宽度构建子树并复用高度变化前的构建结果。 |
| [WidthWidgetBuilder](lists/width-widget-builder.md) | 定义接收构建上下文和最大可用宽度的组件构建函数。 |

## 主题、交互、玻璃与图标（135）

| 条目 | 用途 |
| --- | --- |
| [AdaptiveSizeExt](foundation/adaptive-size-ext.md) | 按系统文字缩放温和调整控件尺寸 |
| [AnimatedGlyph](foundation/animated-glyph.md) | 在 glyph 线稿与填充态之间动画过渡并在填充时轻弹 |
| [AppCorner](foundation/app-corner.md) | 提供应用通用的圆角半径常量和尺寸适配 |
| [appFontFamilyFallback](foundation/app-font-family-fallback.md) | 按平台和首选语言生成中日韩字符字体回退链 |
| [AppInputBorder](foundation/app-input-border.md) | 以连续超椭圆圆角绘制输入框边框 |
| [AppRadius](foundation/app-radius.md) | 构建预设或按边分配的 BorderRadius |
| [AppShape](foundation/app-shape.md) | 提供与应用圆角规范一致的轮廓形状 |
| [AppSurfaceThemeExt](foundation/app-surface-theme-ext.md) | 读取主题数据中用于浮层的表面主题 |
| [AppTextStyle](foundation/app-text-style.md) | 定义接近 iOS Dynamic Type 的应用文字层级 |
| [ArrivalCacheExtentBuilder](foundation/arrival-cache-extent-builder.md) | 在 route 稳定前将列表预缓存范围设为零 |
| [ArrivalCacheExtentMixin](foundation/arrival-cache-extent-mixin.md) | 向 State 提供 route 到达期间使用的缓存范围 |
| [ArrivalHold](foundation/arrival-hold.md) | 在页面首次构建未就绪时暂缓路由进入动画 |
| [arrivalHoldLimit](foundation/arrival-hold-limit.md) | 限制首帧到达等待对路由转场的延迟 |
| [ArrivingSimulation](foundation/arriving-simulation.md) | 在弹簧越过目标时提前结束模拟并落在目标值 |
| [bannerBarClearance](foundation/banner-bar-clearance.md) | 横幅相对页面栏的标准避让距离 |
| [baseInfoEdgeInsetsOf](foundation/base-info-edge-insets-of.md) | 获取随文字缩放温和变化的 16 像素信息边距 |
| [BottomInsetScope](foundation/bottom-inset-scope.md) | 提供页面底部浮层占用的附加避让距离 |
| [BuildContextExtension](foundation/build-context-extension.md) | 集中读取页面布局、主题和系统动画偏好 |
| [CaptionGlyph](foundation/caption-glyph.md) | 表示桌面窗口标题栏的最小化、最大化、还原和关闭操作图形 |
| [CaptionIcon](foundation/caption-icon.md) | 绘制 Windows 桌面窗口标题栏风格的小型控制图标 |
| [ChromeSurfaceExt](foundation/chrome-surface-ext.md) | 读取适合顶栏等 chrome 的表面颜色 |
| [ColorExtension](foundation/color-extension.md) | 提供颜色透明度、HCT 色调和十六进制便捷访问 |
| [Colors](foundation/colors.md) | 提供常用透明、黑色与白色常量 |
| [ColorScheme](foundation/color-scheme.md) | 保存组件使用的明暗、内容、轮廓与表面颜色角色 |
| [ColorSchemeExtension](foundation/color-scheme-extension.md) | 添加纯黑模式、系统遮罩和成功警告语义色 |
| [ColorStyle](foundation/color-style.md) | 选择由种子色生成配色时采用的色调风格 |
| [commonDuration](foundation/common-duration.md) | 提供 300 毫秒的通用过渡时长 |
| [controlSingleActivator](foundation/control-single-activator.md) | 生成遵循 macOS Command 和其他平台 Control 习惯的单键组合 |
| [DeferredPushRouteMixin](foundation/deferred-push-route-mixin.md) | 将 TransitionRoute 的进入动画推迟到首帧之后启动 |
| [DragBackRouteMixin](foundation/drag-back-route-mixin.md) | 为 ModalRoute 提供跟手回退、速度判定与弹簧归位 |
| [dropletSpring](foundation/droplet-spring.md) | 水滴动效使用的标准弹簧参数 |
| [Easing](foundation/easing.md) | 提供组件过渡使用的标准贝塞尔曲线 |
| [ElevatedSurfaceExt](foundation/elevated-surface-ext.md) | 计算深色主题中抬高后的表面色阶 |
| [ElevatedSurfaceTheme](foundation/elevated-surface-theme.md) | 为浮起的内容区域注入抬高后的主题 |
| [fadeTabCurve](foundation/fade-tab-curve.md) | 标签页切换使用的标准 easeInOut 曲线 |
| [fadeTabDuration](foundation/fade-tab-duration.md) | 标签页淡入淡出使用的标准时长 |
| [FloatingBarScope](foundation/floating-bar-scope.md) | 发布浮动应用栏压入正文的高度 |
| [FocusMovedByKey](foundation/focus-moved-by-key.md) | 追踪最近一次焦点移动是否来自键盘或遥控器 |
| [FocusRing](foundation/focus-ring.md) | 在子树获得焦点时沿指定轮廓绘制聚焦环 |
| [focusRingSide](foundation/focus-ring-side.md) | 按主题主色生成标准聚焦描边 |
| [frameIntervalOf](foundation/frame-interval-of.md) | 根据当前显示器刷新率计算单帧时长 |
| [glassFillOf](foundation/glass-fill-of.md) | 按当前明暗方案取得玻璃缺省填色 |
| [Glyph](foundation/glyph.md) | 将一组矢量路径组合成可填充动画的图标 |
| [GlyphArc](foundation/glyph-arc.md) | 绘制圆周上的开放弧线段 |
| [GlyphBox](foundation/glyph-box.md) | 在图标网格中创建连续超椭圆矩形轮廓 |
| [GlyphCircle](foundation/glyph-circle.md) | 在图标网格中创建圆形主体或细节点 |
| [GlyphIcon](foundation/glyph-icon.md) | 根据图标主题绘制指定 glyph 并支持填充态 |
| [GlyphLink](foundation/glyph-link.md) | 绘制两个圆节点之间且端点缩进的线条 |
| [GlyphOval](foundation/glyph-oval.md) | 以左右上下边界构造椭圆路径 |
| [GlyphPainter](foundation/glyph-painter.md) | 在任意绘制尺寸内绘制 glyph 线稿并按进度转换填充 |
| [GlyphPath](foundation/glyph-path.md) | 从 SVG path data 创建图标网格中的矢量路径 |
| [GlyphPolyline](foundation/glyph-polyline.md) | 由可逐点圆角化的顶点列表生成折线路径 |
| [GlyphRole](foundation/glyph-role.md) | 指定图标路径承担主体、细节或线条的绘制语义 |
| [Glyphs](foundation/glyphs.md) | 提供包内通用导航、编辑和工具图标集合 |
| [GlyphShape](foundation/glyph-shape.md) | 定义图标可绘制的矢量形状基类 |
| [GlyphVertex](foundation/glyph-vertex.md) | 保存折线顶点坐标及可选圆角半径 |
| [gooOutline](foundation/goo-outline.md) | 由胶囊矩形与相邻融合值计算联合轮廓 |
| [gooPairDepth](foundation/goo-pair-depth.md) | 测量胶囊相对圆角面板及融合范围的深入程度 |
| [gooPairOutline](foundation/goo-pair-outline.md) | 计算一块圆角面板与胶囊融合后的轮廓 |
| [GooPane](foundation/goo-pane.md) | 将单个子树标记为 GooSurface 中可膨胀融合的胶囊 |
| [GooSurface](foundation/goo-surface.md) | 将相邻按压按钮绘制为互相流动的融合胶囊表面 |
| [IconButtonData](foundation/icon-button-data.md) | 保存图标按钮展示、点击、提示与加载选择状态 |
| [isRouteMoving](foundation/is-route-moving.md) | 检查当前页面承载或覆盖它的 route 是否仍在转场或手势中 |
| [ItemPosition](foundation/item-position.md) | 表示列表项处于首尾、中间或唯一位置 |
| [ItemPositionProvider](foundation/item-position-provider.md) | 在列表项子树中提供起始、中间或末尾位置 |
| [KeepScope](foundation/keep-scope.md) | 请求懒构建列表保留子树状态 |
| [KeyboardInsetHold](foundation/keyboard-inset-hold.md) | 页面被覆盖或处于非活动标签时冻结键盘底部 inset |
| [kMinInteractiveDimension](foundation/k-min-interactive-dimension.md) | 交互控件建议采用的最小尺寸常量 |
| [kThemeAnimationDuration](foundation/k-theme-animation-duration.md) | 主题切换的默认动画时长 |
| [LiquidGlass](foundation/liquid-glass.md) | 在子内容后绘制可模糊、折射并响应按压的玻璃 pane |
| [LiquidGlassCapture](foundation/liquid-glass-capture.md) | 表示最近一帧玻璃背景捕获及各 pane atlas 布局 |
| [liquidGlassCornerCurves](foundation/liquid-glass-corner-curves.md) | 为玻璃 shader 计算四角圆角曲线描述 |
| [LiquidGlassCorners](foundation/liquid-glass-corners.md) | 以 BorderRadius 描述 pane 的超椭圆圆角形状 |
| [LiquidGlassFade](foundation/liquid-glass-fade.md) | 按图层透明度淡出子树并保留其中玻璃的背景采样语义 |
| [LiquidGlassGlow](foundation/liquid-glass-glow.md) | 描述玻璃局部受光的中心、扩散范围和亮度 |
| [LiquidGlassGoo](foundation/liquid-glass-goo.md) | 以路径、胶囊矩形及融合量描述 goo 型玻璃 |
| [LiquidGlassGroup](foundation/liquid-glass-group.md) | 令一组玻璃 pane 共享同一光学层级 |
| [LiquidGlassHost](foundation/liquid-glass-host.md) | 捕获子树后方图层并向内部玻璃 pane 提供采样图 |
| [LiquidGlassOutline](foundation/liquid-glass-outline.md) | 以局部坐标 Path 定义 pane 的自定义轮廓 |
| [LiquidGlassPane](foundation/liquid-glass-pane.md) | 将自定义绘制的几何注册为可被 Host 捕获的玻璃层 |
| [liquidGlassProfile](foundation/liquid-glass-profile.md) | 计算路径沿中心辐射方向的轮廓采样数据 |
| [LiquidGlassQuality](foundation/liquid-glass-quality.md) | 选择液态玻璃的标准或高质量渲染层级 |
| [LiquidGlassRim](foundation/liquid-glass-rim.md) | 配置玻璃超椭圆边缘不同方位的暗线和亮度 |
| [LiquidGlassScope](foundation/liquid-glass-scope.md) | 为子树启用玻璃控件并设置全局质量层级 |
| [LiquidGlassShape](foundation/liquid-glass-shape.md) | 表示自定义 LiquidGlassPane 绘制时使用的玻璃几何 |
| [LiquidGlassStyle](foundation/liquid-glass-style.md) | 描述玻璃的色调、霜化、折射、边缘高光和光学强度 |
| [LiquidGlassVeil](foundation/liquid-glass-veil.md) | 在子内容后放置可动画的玻璃感遮罩层 |
| [listHeaderPaddingOf](foundation/list-header-padding-of.md) | 获取适配列表分组标题的标准内边距 |
| [listRowMinHeight](foundation/list-row-min-height.md) | 列表行建议的最小高度常量 |
| [listRowVerticalPadding](foundation/list-row-vertical-padding.md) | 列表行内容的基准垂直留白 |
| [menuShadows](foundation/menu-shadows.md) | 生成菜单或警告框使用的单层宽阴影 |
| [midDuration](foundation/mid-duration.md) | 提供 200 毫秒的通用中等过渡时长 |
| [MinFilledButtonTheme](foundation/min-filled-button-theme.md) | 为后代填充按钮采用较小内边距与紧凑触控布局 |
| [MinIconButtonTheme](foundation/min-icon-button-theme.md) | 为后代图标按钮设置紧凑尺寸与自适应图标大小 |
| [PageActivityScope](foundation/page-activity-scope.md) | 向子树标记当前页面是否活跃 |
| [PageFocusScope](foundation/page-focus-scope.md) | 为一页建立独立的焦点范围与边界行为 |
| [pageToolbarHeight](foundation/page-toolbar-height.md) | 页面工具栏的标准高度常量 |
| [PageTraversalPolicy](foundation/page-traversal-policy.md) | 让页面焦点在本页无目标时按屏幕位置跨 scope 移动 |
| [PressRegion](foundation/press-region.md) | 为任意子树添加点击、hover、焦点与键盘激活行为 |
| [PressSparkles](foundation/press-sparkles.md) | 管理按压时产生的短暂粒子并将其绘制到画布 |
| [PressSurface](foundation/press-surface.md) | 组合填充、按压墨水、焦点环、文本样式与命中区域 |
| [ProxyDecoratorProvider](foundation/proxy-decorator-provider.md) | 标注当前子树是否为拖动代理及其抬升量 |
| [RemoteFocusAdapter](foundation/remote-focus-adapter.md) | 为遥控器和方向键输入适配焦点遍历与键盘行为 |
| [remoteSelectKeys](foundation/remote-select-keys.md) | 集中列出遥控器与回车的确认键 |
| [riseAndFall](foundation/rise-and-fall.md) | 计算先升后降的峰形动画值 |
| [RouteMotionHoldMixin](foundation/route-motion-hold-mixin.md) | 将页面刷新合并到 route 转场和交互结束后执行 |
| [RouteSettledMixin](foundation/route-settled-mixin.md) | 在页面带入它的 route 完成进入后调用一次回调 |
| [seededColorScheme](foundation/seeded-color-scheme.md) | 从种子色与亮度生成完整的语义配色 |
| [sheetAppBarHeight](foundation/sheet-app-bar-height.md) | 紧凑 sheet 标题栏高度常量 |
| [SheetDismissHandler](foundation/sheet-dismiss-handler.md) | 表示 sheet 内容处理关闭请求后完成或拒绝的异步回调 |
| [SheetDismissScope](foundation/sheet-dismiss-scope.md) | 允许 sheet 内容接管拖离或点按外部的关闭决策 |
| [SheetOverhangScope](foundation/sheet-overhang-scope.md) | 发布 sheet 当前 detent 下方的遮挡量 |
| [SheetProvider](foundation/sheet-provider.md) | 暴露当前 sheet 类型、嵌套弹出和关闭回调 |
| [sheetScrollController](foundation/sheet-scroll-controller-function.md) | 按所在页面环境创建可交给滚动视图的控制器 |
| [SheetScrollControllerFactory](foundation/sheet-scroll-controller-factory.md) | 创建带初始滚动偏移的 sheet 页面控制器 |
| [SheetScrollScope](foundation/sheet-scroll-scope.md) | 向 sheet 页面提供专属滚动控制器工厂 |
| [sheetToolbarHeight](foundation/sheet-toolbar-height.md) | sheet 内工具栏的标准高度常量 |
| [SpringCurve](foundation/spring-curve.md) | 将弹簧前段映射为最终严格落在一的动画曲线 |
| [Surface](foundation/surface.md) | 在形状内承载子内容、默认文字样式与可选阴影 |
| [SurfaceContext](foundation/surface-context.md) | 从 BuildContext 读取当前与提升后的表面层级 |
| [SurfaceLevel](foundation/surface-level.md) | 表示页面、卡片、区块或内嵌控件所在的表面层级 |
| [SurfaceScope](foundation/surface-scope.md) | 将当前 SurfaceLevel 发布给后代组件 |
| [systemFontOf](foundation/system-font-of.md) | 查询平台系统字体及可选拉丁回退列表 |
| [TapTargetSize](foundation/tap-target-size.md) | 选择控件使用留白目标尺寸还是内容紧凑尺寸 |
| [TextStyleExtension](foundation/text-style-extension.md) | 快速派生淡化文字和等宽数字样式 |
| [Theme](foundation/theme.md) | 将 ThemeData 与图标主题注入后代组件 |
| [ThemeCrossFade](foundation/theme-cross-fade.md) | 切换主题后将上一帧作为淡出快照覆盖显示 |
| [ThemeData](foundation/theme-data.md) | 汇总配色、平台字体、密度、触控尺寸与脚手架背景 |
| [ThemeMode](foundation/theme-mode.md) | 标记应用所选的系统、浅色或深色主题模式 |
| [TopInsetScope](foundation/top-inset-scope.md) | 覆盖页面正文需避让的顶部 inset |
| [UiLocalizations](foundation/ui-localizations.md) | 定义 Prism UI 自带操作标签的本地化接口 |
| [ViewScope](foundation/view-scope.md) | 向子树发布窗口尺寸、移动端标志和标题栏控件占用 |
| [ViewScopeAspect](foundation/view-scope-aspect.md) | 标记 ViewScope 中可独立监听的窗口环境维度 |
| [VisualDensity](foundation/visual-density.md) | 以四像素步长调整控件约束的紧凑程度 |
| [whenNothingAnimates](foundation/when-nothing-animates.md) | 等待调度器短暂没有活动 ticker |
