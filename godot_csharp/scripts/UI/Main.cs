using Godot;
using System.IO;
using SlimeBottle.Api;
using SlimeBottle.Content;
using SlimeBottle.Data;
using SlimeBottle.Flow;
using SlimeBottle.Runtime;
using SlimeBottle.Serialization;
using SlimeBottle.Tests;

public partial class Main : Control
{
	[Export] public int MaxRounds { get; set; } = 5;
	[Export] public int CardsPerRound { get; set; } = 5;
	[Export] public double TargetSize { get; set; } = 25.0;
	[Export] public double InitialSlimeSize { get; set; } = 4.0;
	[Export] public string StartingDeckCsv { get; set; } = "分裂,分裂,吞噬,吞噬,甘露,甘露,喂食,喂食";
	[Export] public string OpeningHandCsv { get; set; } = "分裂,甘露,吞噬";
	[Export] public string NegativeDeckCsv { get; set; } = "空,裂变,融合,削弱2,侵蚀1,虚无,粘滞3,衰变,溢出,冬眠,饥荒,拍扁,瘟疫,坍缩,死亡审判,大浪淘沙,过敏,石化";
	[Export] public string CardCsvPath { get; set; } = "res://../card.csv";
	[Export] public string DebuffCsvPath { get; set; } = "res://../debuff.csv";
	[Export] public string MapPath { get; set; } = "res://../map.md";

	private static readonly Vector2[] SlimeSlots =
	[
		new(0.25f, 0.42f),
		new(0.50f, 0.58f),
		new(0.74f, 0.42f),
		new(0.30f, 0.66f),
		new(0.50f, 0.31f),
		new(0.64f, 0.66f),
		new(0.39f, 0.34f),
		new(0.78f, 0.63f)
	];

	private GameEngine? _engine;
	private Control _slimeContainer = null!;
	private Control _handContainer = null!;
	private BaseButton _deckButton = null!;
	private BaseButton _endRoundButton = null!;
	private CanvasLayer _deckOverlay = null!;
	private Button _deckCloseButton = null!;
	private string _deckOverlayMode = "run";
	private int _pendingCardInstanceId = -1;
	private readonly List<int> _pendingTargets = [];

	private AimProgressPanel _aimPanel = null!;
	private RoundStatusPanel _roundPanel = null!;
	private TopActions _topActions = null!;
	private BottleField _bottleField = null!;
	private HandPanel _handPanel = null!;
	private TargetingLayer _targetingLayer = null!;
	private OverlaysPanel _overlaysPanel = null!;
	private RewardChoiceScreen _rewardChoiceScreen = null!;
	private ColorRect _workbenchShade = null!;
	private VBoxContainer _stage = null!;
	private HBoxContainer _mainPlayArea = null!;
	private VBoxContainer _leftHudColumn = null!;
	private VBoxContainer _centerPanel = null!;
	private VBoxContainer _rightHudColumn = null!;
	private GridOverlay? _gridOverlay;

	private readonly List<IUiPanel> _panels = [];

	private string[] _startupArgs = [];
	private Vector2? _snapshotViewportSize;
	private bool _snapshotPending;
	private int _snapshotFramesRemaining;
	private bool _modalOverlayWasOpen;

	public GameEngine? Engine => _engine;
	public List<int> PendingTargets => _pendingTargets;
	public string DeckOverlayMode => _deckOverlayMode;
	public bool IsModalOverlayOpen => (_deckOverlay != null && _deckOverlay.Visible) || (_rewardChoiceScreen != null && _rewardChoiceScreen.Visible);

	public override void _Ready()
	{
		var args = OS.GetCmdlineUserArgs();
		_startupArgs = args;
		if (args.Contains("--self-test"))
		{
			var ok = SelfTest.Run(this);
			GD.Print(ok ? "SLIME_CSHARP_SELF_TEST_OK" : "SLIME_CSHARP_SELF_TEST_FAIL");
			GetTree().Quit(ok ? 0 : 1);
			return;
		}

		if (args.Contains("--agent-api"))
		{
			var api = new AgentApi(CreateConfiguredEngine, args);
			GetTree().Quit(api.Run());
			return;
		}

		_snapshotViewportSize = SnapshotSizeFromArgs(args);
		if (_snapshotViewportSize.HasValue)
			ApplySnapshotWindowSize(_snapshotViewportSize.Value);

		BindView();
		InitializeGridOverlay();
		InitializeKeywordTooltipLayer();
		Resized += ApplyResponsiveLayout;
		ApplyResponsiveLayout();

		_engine = CreateConfiguredEngine();
		AddChild(_engine);
		_engine.StateChanged += RefreshUi;

		// 初始化子面板控制器，并将 this 传入
		foreach (var panel in _panels)
		{
			panel.InitializePanel(this);
		}

		// 映射内部字段，维持与 UI Smoke Test 的完美兼容性
		_handContainer = _handPanel.HandContainer;
		_slimeContainer = _bottleField.SlimeContainer;
		_endRoundButton = _handPanel.EndRoundButton;
		_deckButton = _topActions.GetNode<BaseButton>("%DeckButton");
		_deckOverlay = _overlaysPanel.DeckOverlay;
		_deckCloseButton = _overlaysPanel.DeckOverlayCloseButton;

		_engine.StartNewRun(42);

		RefreshUi();
		ApplyDebugUiArgs(args);

		if (args.Contains("--ui-smoke-test"))
		{
			var ok = RunUiSmokeTest();
			GD.Print(ok ? "SLIME_CSHARP_UI_SMOKE_OK" : "SLIME_CSHARP_UI_SMOKE_FAIL");
			GetTree().Quit(ok ? 0 : 1);
			return;
		}

		if (args.Contains("--ui-snapshot"))
		{
			ApplySnapshotScenario(args);
			ScheduleUiSnapshotCapture();
		}
	}

	public override void _Input(InputEvent @event)
	{
		if (_pendingCardInstanceId < 0)
			return;
		if (@event is not InputEventMouseButton { ButtonIndex: MouseButton.Right, Pressed: true })
			return;

		CancelPendingCard();
		GetViewport().SetInputAsHandled();
	}

	public GameEngine CreateConfiguredEngine()
	{
		var config = BuildConfig();
		var content = ContentDatabase.Load(config);
		var engine = new GameEngine();
		engine.Initialize(config, content);
		return engine;
	}

	public GameRulesConfig BuildConfig()
	{
		return new GameRulesConfig
		{
			MaxRounds = MaxRounds,
			CardsPerRound = CardsPerRound,
			TargetSize = TargetSize,
			InitialSlimeSize = InitialSlimeSize,
			CardCsvPath = CardCsvPath,
			DebuffCsvPath = DebuffCsvPath,
			MapPath = MapPath,
			StartingDeck = SplitCsv(StartingDeckCsv),
			OpeningHand = SplitCsv(OpeningHandCsv),
			NegativeDeck = SplitCsv(NegativeDeckCsv),
			Battles = ContentDatabase.LoadBattles(MapPath)
		};
	}

	private void BindView()
	{
		_workbenchShade = GetNode<ColorRect>("WorkbenchShade");
		_stage = GetNode<VBoxContainer>("Stage");
		_mainPlayArea = GetNode<HBoxContainer>("Stage/MainPlayArea");
		_leftHudColumn = GetNode<VBoxContainer>("Stage/MainPlayArea/LeftHudColumn");
		_centerPanel = GetNode<VBoxContainer>("Stage/MainPlayArea/CenterPanel");
		_rightHudColumn = GetNode<VBoxContainer>("Stage/MainPlayArea/RightHudColumn");
		_aimPanel = GetNode<AimProgressPanel>("%AimProgressPanel");
		_roundPanel = GetNode<RoundStatusPanel>("%RoundStatusPanel");
		_topActions = GetNode<TopActions>("%TopActions");
		_bottleField = GetNode<BottleField>("%BottleField");
		_handPanel = GetNode<HandPanel>("%HandPanel");
		_targetingLayer = GetNode<TargetingLayer>("%TargetingLayer");
		_overlaysPanel = GetNode<OverlaysPanel>("%Overlays");
		_rewardChoiceScreen = GetNode<RewardChoiceScreen>("%RewardChoiceScreen");

		_panels.Add(_aimPanel);
		_panels.Add(_roundPanel);
		_panels.Add(_topActions);
		_panels.Add(_bottleField);
		_panels.Add(_handPanel);
		_panels.Add(_targetingLayer);
		_panels.Add(_rewardChoiceScreen);
		_panels.Add(_overlaysPanel);
	}

	private void InitializeGridOverlay()
	{
		_gridOverlay = new GridOverlay
		{
			Name = "GridOverlay",
			AnchorLeft = 0.0f,
			AnchorTop = 0.0f,
			AnchorRight = 1.0f,
			AnchorBottom = 1.0f,
			GrowHorizontal = GrowDirection.Both,
			GrowVertical = GrowDirection.Both,
			MouseFilter = MouseFilterEnum.Ignore,
			Visible = false,
			ZIndex = (int)RenderingServer.CanvasItemZMax - 1
		};
		AddChild(_gridOverlay);
	}

	private void ApplyResponsiveLayout()
	{
		if (_stage == null)
			return;

		var viewportSize = _snapshotViewportSize ?? Size;
		if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
			viewportSize = GetViewportRect().Size;

		var metrics = UiLayoutMetrics.ForViewport(viewportSize);

		_stage.AddThemeConstantOverride("separation", metrics.StageGap);
		_mainPlayArea.AddThemeConstantOverride("separation", metrics.MainGap);
		_leftHudColumn.AddThemeConstantOverride("separation", metrics.ColumnGap);
		_centerPanel.AddThemeConstantOverride("separation", metrics.ColumnGap);
		_rightHudColumn.AddThemeConstantOverride("separation", metrics.ColumnGap);
		_topActions.AddThemeConstantOverride("separation", metrics.TopActionGap);

		_leftHudColumn.CustomMinimumSize = new Vector2(metrics.LeftWidth, 0.0f);
		_aimPanel.CustomMinimumSize = new Vector2(metrics.LeftWidth, metrics.AimHeight);
		_rightHudColumn.CustomMinimumSize = new Vector2(metrics.RightWidth, 0.0f);
		_roundPanel.CustomMinimumSize = new Vector2(metrics.RoundWidth, metrics.RoundHeight);
		_handPanel.CustomMinimumSize = new Vector2(0.0f, metrics.HandHeight);
		foreach (var child in _topActions.GetChildren().OfType<Control>())
		{
			child.CustomMinimumSize = new Vector2(metrics.ActionSize, metrics.ActionSize);
		}
		_workbenchShade.OffsetTop = -metrics.WorkbenchShadeInset;
	}

	private void ApplyDebugUiArgs(string[] args)
	{
		if (_gridOverlay == null)
			return;

		_gridOverlay.Visible = args.Contains("--show-ui-grid");
		_gridOverlay.QueueRedraw();
	}

	private static Vector2? SnapshotSizeFromArgs(IEnumerable<string> args)
	{
		var value = ArgValue(args, "--snapshot-size=");
		if (string.IsNullOrWhiteSpace(value))
			return null;

		var parts = value.Split('x', 'X');
		if (parts.Length != 2)
			return null;
		return int.TryParse(parts[0], out var width) && int.TryParse(parts[1], out var height) && width > 0 && height > 0
			? new Vector2(width, height)
			: null;
	}

	private void ApplySnapshotWindowSize(Vector2 size)
	{
		var window = GetWindow();
		if (window == null)
			return;

		var windowSize = new Vector2I(Mathf.RoundToInt(size.X), Mathf.RoundToInt(size.Y));
		window.Size = windowSize;
		window.ContentScaleAspect = Window.ContentScaleAspectEnum.Expand;
		window.ContentScaleSize = windowSize;
	}

	private void ApplySnapshotScenario(IEnumerable<string> args)
	{
		var mode = ArgValue(args, "--snapshot-mode=") ?? "battle";
		if (mode == "deck")
			OpenDeckOverlay("run");
	}

	private void ScheduleUiSnapshotCapture()
	{
		_snapshotPending = true;
		_snapshotFramesRemaining = 4;
	}

	private void UpdateUiSnapshotCapture()
	{
		if (!_snapshotPending)
			return;
		if (_snapshotFramesRemaining-- > 0)
			return;

		_snapshotPending = false;
		CaptureUiSnapshotFromArgs();
	}

	private void CaptureUiSnapshotFromArgs()
	{
		var path = ArgValue(_startupArgs, "--snapshot-path=") ?? "/tmp/slime-ui-snapshot.png";
		var directory = Path.GetDirectoryName(path);
		if (!string.IsNullOrWhiteSpace(directory))
			Directory.CreateDirectory(directory);

		if (DisplayServer.GetName().Contains("headless", StringComparison.OrdinalIgnoreCase))
		{
			WriteUiLayoutReport(path);
			GetTree().Quit(0);
			return;
		}

		var image = GetViewport().GetTexture()?.GetImage();
		if (image == null || image.IsEmpty())
		{
			WriteUiLayoutReport(path);
			GetTree().Quit(0);
			return;
		}

		var error = image.SavePng(path);
		if (error == Error.Ok)
			GD.Print($"SLIME_CSHARP_UI_SNAPSHOT {path}");
		else
			GD.PushError($"UI snapshot failed: {error}");
		GetTree().Quit(error == Error.Ok ? 0 : 1);
	}

	private void WriteUiLayoutReport(string requestedPath)
	{
		var reportPath = Path.ChangeExtension(requestedPath, ".layout.txt");
			var viewportSize = _snapshotViewportSize ?? GetViewportRect().Size;
			var metrics = UiLayoutMetrics.ForViewport(viewportSize);
			var lines = new List<string>
			{
				$"viewport={viewportSize.X:0}x{viewportSize.Y:0}",
				$"display_server={DisplayServer.GetName()}",
				$"grid_margin={metrics.Grid.Margin:0}",
				$"grid_gutter={metrics.Grid.Gutter:0}",
				$"grid_column={metrics.Grid.ColumnWidth:0.##}",
				$"stage_gap={metrics.StageGap}",
				$"main_gap={metrics.MainGap}",
				$"left_width={metrics.LeftWidth:0}",
				$"right_width={metrics.RightWidth:0}",
				$"hand_height={metrics.HandHeight:0}",
				$"action_size={metrics.ActionSize:0}",
				$"grid_overlay_visible={_gridOverlay?.Visible == true}",
				$"deck_overlay_visible={_deckOverlay?.Visible == true}",
				$"reward_choice_screen_visible={_rewardChoiceScreen.Visible}"
			};
		var mainHeight = Math.Max(0.0f, viewportSize.Y - metrics.HandHeight - metrics.StageGap);
		var centerX = metrics.LeftWidth + metrics.MainGap;
		var centerWidth = Math.Max(0.0f, viewportSize.X - metrics.LeftWidth - metrics.RightWidth - metrics.MainGap * 2.0f);
		var rightX = viewportSize.X - metrics.RightWidth;
		lines.Add($"expected:Stage x=0 y=0 w={viewportSize.X:0} h={viewportSize.Y:0}");
		lines.Add($"expected:MainPlayArea x=0 y=0 w={viewportSize.X:0} h={mainHeight:0}");
		lines.Add($"expected:LeftHudColumn x=0 y=0 w={metrics.LeftWidth:0} h={mainHeight:0}");
		lines.Add($"expected:CenterPanel x={centerX:0} y=0 w={centerWidth:0} h={mainHeight:0}");
		lines.Add($"expected:RightHudColumn x={rightX:0} y=0 w={metrics.RightWidth:0} h={mainHeight:0}");
		lines.Add($"expected:HandPanel x=0 y={mainHeight + metrics.StageGap:0} w={viewportSize.X:0} h={metrics.HandHeight:0}");

		AddRectReport(lines, "Stage");
		AddRectReport(lines, "Stage/MainPlayArea");
		AddRectReport(lines, "Stage/MainPlayArea/LeftHudColumn");
		AddRectReport(lines, "Stage/MainPlayArea/LeftHudColumn/AimProgressPanel");
		AddRectReport(lines, "Stage/MainPlayArea/CenterPanel/BottleField");
		AddRectReport(lines, "Stage/MainPlayArea/RightHudColumn");
		AddRectReport(lines, "Stage/MainPlayArea/RightHudColumn/TopActions");
		AddRectReport(lines, "Stage/MainPlayArea/RightHudColumn/RoundStatusPanel");
		AddRectReport(lines, "Stage/HandPanel");
		AddRectReport(lines, "Overlays/DeckOverlay/DeckOverlayRoot/DeckOverlaySurface");
		AddRectReport(lines, "RewardChoiceScreen/RewardRoot/RewardSurface");
		File.WriteAllText(reportPath, string.Join(System.Environment.NewLine, lines) + System.Environment.NewLine);
		GD.Print($"SLIME_CSHARP_UI_LAYOUT_REPORT {reportPath}");
	}

	private void AddRectReport(List<string> lines, NodePath path)
	{
		var node = GetNodeOrNull<Control>(path);
		if (node == null)
			return;

		var rect = node.GetGlobalRect();
		lines.Add($"{path} x={rect.Position.X:0.##} y={rect.Position.Y:0.##} w={rect.Size.X:0.##} h={rect.Size.Y:0.##}");
	}

	private static string? ArgValue(IEnumerable<string> args, string prefix)
	{
		return args.FirstOrDefault(arg => arg.StartsWith(prefix, StringComparison.Ordinal))?[prefix.Length..];
	}

	public void RestartRun()
	{
		_pendingCardInstanceId = -1;
		_pendingTargets.Clear();
		_engine?.StartNewRun(42);
		RefreshUi();
	}

	public void RefreshUi()
	{
		if (_engine == null)
			return;

		HideKeywordTooltip();
		DropInvalidPendingCard();
		var state = _engine.State;

		// 驱动所有面板自我刷新
		foreach (var panel in _panels)
		{
			panel.Refresh(state);
		}
		SyncModalInteractionState();
	}

	public void RefreshDeckOverlay(GameState state)
	{
		_overlaysPanel.RefreshDeckOverlay(state);
	}

	public void OnCardPressed(int instanceId)
	{
		if (_engine == null)
			return;
		var state = _engine.State;
		var card = state.Hand.Cards.FirstOrDefault(item => item.InstanceId == instanceId);
		if (card == null || CardIsDisabled(state, card))
			return;

		if (_pendingCardInstanceId == instanceId)
		{
			CancelPendingCard();
			return;
		}
		if (_pendingCardInstanceId >= 0)
			return;

		var targetsNeeded = CardTargetsNeeded(card);
		if (targetsNeeded == 0)
		{
			CommitCard(card);
			return;
		}

		_pendingCardInstanceId = instanceId;
		_pendingTargets.Clear();
		_engine.Log($"{card.Name}：请选择 {targetsNeeded} 个目标。");
		RefreshUi();
	}

	public void OnSlimePressed(int slimeId)
	{
		if (_engine == null)
			return;
		if (_engine.State.GameOver || _engine.State.AwaitingReward)
			return;
		if (_pendingCardInstanceId >= 0)
		{
			AddPendingTarget(slimeId);
			return;
		}

		_engine.State.SelectedSlimeId = slimeId;
		RefreshUi();
	}

	private void AddPendingTarget(int slimeId)
	{
		if (_engine == null)
			return;
		var card = PendingCard();
		if (card == null || _engine.State.FindSlime(slimeId) == null)
			return;
		var existingTargetIndex = _pendingTargets.IndexOf(slimeId);
		if (existingTargetIndex >= 0)
		{
			if (existingTargetIndex != _pendingTargets.Count - 1)
			{
				_engine.Log("请先取消最后一个已选目标。");
				return;
			}

			_pendingTargets.RemoveAt(existingTargetIndex);
			var targetsNeededAfterCancel = CardTargetsNeeded(card);
			_engine.Log($"已取消选择 #{slimeId}，还需 {targetsNeededAfterCancel - _pendingTargets.Count} 个目标。");
			RefreshUi();
			return;
		}

		_pendingTargets.Add(slimeId);
		var targetsNeeded = CardTargetsNeeded(card);
		if (_pendingTargets.Count >= targetsNeeded)
		{
			CommitCard(card);
			return;
		}

		_engine.Log($"已选择 #{slimeId}，还需 {targetsNeeded - _pendingTargets.Count} 个目标。");
		RefreshUi();
	}

	private void CommitCard(CardInstance card)
	{
		if (_engine == null)
			return;

		var targetsNeeded = CardTargetsNeeded(card);
		var primary = targetsNeeded >= 1 ? _pendingTargets[0] : -1;
		var secondary = targetsNeeded >= 2 ? _pendingTargets[1] : -1;
		var statusChoice = "";
		if (card.Definition.TargetMode == CardTargetMode.State && primary > 0)
		{
			var target = _engine.State.FindSlime(primary);
			if (target != null)
				statusChoice = _engine.DominantStatusName(target);
		}

		_pendingCardInstanceId = -1;
		_pendingTargets.Clear();
		_engine.PlayCard(card.Name, primary, secondary, statusChoice);
		RefreshUi();
	}

	private void CancelPendingCard()
	{
		if (_engine == null)
			return;
		var cardName = PendingCard()?.Name ?? "?";
		_pendingCardInstanceId = -1;
		_pendingTargets.Clear();
		_engine.Log($"已取消 {cardName} 的目标选择。");
		RefreshUi();
	}

	public void OnEndRoundPressed()
	{
		if (_pendingCardInstanceId >= 0)
		{
			CancelPendingCard();
			return;
		}
		_engine?.EndPlayerPhase();
		RefreshUi();
	}

	private bool RunUiSmokeTest()
	{
		try
		{
			var overlays = GetNode<Control>("Overlays");
			Require(overlays.MouseFilter == Control.MouseFilterEnum.Ignore, "Overlays 根节点不应拦截常规战斗点击。");
			Require(_handContainer.GetChildCount() > 0, "手牌按钮没有生成。");
			Require(_slimeContainer.GetChildCount() > 0, "史莱姆按钮没有生成。");
			Require(!_endRoundButton.Disabled, "结束回合按钮不应在首回合禁用。");

			var firstCard = _handContainer.GetChildren().OfType<CardUI>().First();
			Require(firstCard.HoverTooltipText.Contains("词条说明", StringComparison.Ordinal), "手牌悬停提示缺少词条说明。");
			ShowKeywordTooltip(firstCard, firstCard.HoverTooltipText);
			Require(_keywordTooltipPanel.Visible, "词条提示面板没有显示。");
			Require(_keywordTooltipPanel.GetParent() is CanvasLayer { Layer: > 30 }, "词条提示没有放到高于弹层的 CanvasLayer。");
			Require(_keywordTooltipPanel.GlossaryEntryCount > 0, "词条提示面板没有生成右侧词条条目。");
			HideKeywordTooltip(firstCard);

			ShowKeywordTooltip(_endRoundButton, "结束回合\n不含词条的简单说明。");
			Require(_keywordTooltipPanel.Visible, "简单悬停提示面板没有显示。");
			Require(_keywordTooltipPanel.GlossaryEntryCount == 0 && !_keywordTooltipPanel.GlossaryColumnVisible, "简单悬停提示不应显示右侧词条栏。");
			HideKeywordTooltip(_endRoundButton);

			firstCard.GetNode<Button>("%ClickShield").EmitSignal(BaseButton.SignalName.Pressed);
			if (_pendingCardInstanceId >= 0)
			{
				var firstSlime = _slimeContainer.GetChildren().OfType<Button>().First();
				firstSlime.EmitSignal(BaseButton.SignalName.Pressed);
			}
			var engine = _engine ?? throw new InvalidOperationException("UI smoke test 需要已初始化的引擎。");
			Require(engine.State.PlaysThisRound > 0, "手牌 pressed 信号没有推进出牌流程。");

			var pairCard = engine.State.Hand.Cards.FirstOrDefault(card => CardTargetsNeeded(card) > 1 && !CardIsDisabled(engine.State, card));
			if (pairCard != null)
			{
				OnCardPressed(pairCard.InstanceId);
				Require(_pendingCardInstanceId == pairCard.InstanceId, "多目标卡牌没有进入目标选择。");

				var firstSlimeId = engine.State.Slimes.OrderBy(slime => slime.Id).First().Id;
				OnSlimePressed(firstSlimeId);
				Require(_pendingTargets.Count == 1 && _pendingTargets[0] == firstSlimeId, "多目标卡牌首次目标选择失败。");

				var selectedButton = _slimeContainer.GetChildren().OfType<Button>().First(button => button.Text.StartsWith("已选", StringComparison.Ordinal));
				Require(selectedButton.GetThemeStylebox("normal") is StyleBoxFlat { ShadowSize: > 0 }, "已选目标没有光晕边框。");

				OnSlimePressed(firstSlimeId);
				Require(_pendingCardInstanceId == pairCard.InstanceId && _pendingTargets.Count == 0, "再次点击已选目标没有取消该目标。");

				_Input(new InputEventMouseButton { ButtonIndex = MouseButton.Right, Pressed = true });
				Require(_pendingCardInstanceId < 0 && _pendingTargets.Count == 0, "右键没有取消待出牌。");
			}

			_deckButton.EmitSignal(BaseButton.SignalName.Pressed);
			Require(_deckOverlay.Visible, "卡组按钮没有打开牌组弹窗。");
			Require(_handContainer is HandLayoutManager { HoverEnabled: false }, "牌组弹层打开后仍允许手牌悬停。");
			RequireDeckOverlayUsesCardUi();
			_deckCloseButton.EmitSignal(BaseButton.SignalName.Pressed);
			Require(!_deckOverlay.Visible, "牌组弹窗关闭按钮没有关闭弹窗。");
			Require(_handContainer is HandLayoutManager { HoverEnabled: true }, "牌组弹层关闭后没有恢复手牌悬停。");

			_endRoundButton.EmitSignal(BaseButton.SignalName.Pressed);
			Require(engine.State.CurrentRound >= 1, "结束回合按钮 pressed 信号没有进入回合流程。");

			RequireRewardChoiceScreenUsesEventIconsAndCards(engine);
			return true;
		}
		catch (Exception ex)
		{
			GD.PushError(ex.ToString());
			return false;
		}
	}

	private void RequireRewardChoiceScreenUsesEventIconsAndCards(GameEngine engine)
	{
		var choicesRoot = _rewardChoiceScreen.GetNode<HFlowContainer>("%RewardChoices");

		engine.State.AwaitingReward = true;
		engine.State.RewardStage = "type";
		engine.State.RewardChoices.Clear();
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.GainPack, Label = "测试卡牌包" });
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.Gold, Label = "测试金币", Gold = 8 });
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.RandomEvent, Label = "测试随机事件" });
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.Skip, Label = "跳过" });
		RefreshUi();
		Require(_rewardChoiceScreen.Visible, "奖励选择场景没有显示。");
		Require(_handContainer is HandLayoutManager { HoverEnabled: false }, "奖励界面打开后仍允许手牌悬停。");
		Require(DescendantsOfType<TextureButton>(choicesRoot).Count() == 3, "奖励事件三选一没有居中剔除跳过大图标。");
		Require(_rewardChoiceScreen.GetNode<Button>("%RewardSkipButton").Visible, "奖励跳过按钮没有放入场景动作区。");

		engine.State.RewardStage = "gain";
		engine.State.RewardChoices.Clear();
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.GainCard, Label = "获得卡牌：甘露", Card = engine.Content.Card("甘露") });
		RefreshUi();
		Require(DescendantsOfType<CardUI>(choicesRoot).Any(), "卡牌包奖励没有渲染 CardUI。");

		engine.State.RewardStage = "shop";
		engine.State.Gold = 100;
		engine.State.RewardChoices.Clear();
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.ShopCard, Label = "分裂 - 9 金币", Card = engine.Content.Card("分裂"), Price = 9 });
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.ShopRefresh, Label = "刷新商品 - 4 金币", Price = 4 });
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.ShopLeave, Label = "离开商店" });
		RefreshUi();
		Require(DescendantsOfType<CardUI>(choicesRoot).Any(), "商店没有渲染真实卡牌。");
		Require(DescendantsOfType<TextureButton>(choicesRoot).Count() >= 2, "商店刷新/离开没有使用图标按钮。");

		engine.State.RewardStage = "slime_upgrade";
		engine.State.RewardChoices.Clear();
		engine.State.RewardChoices.Add(new RewardChoice { Kind = RewardKind.SlimeUpgrade, Label = "初始状态：胃袋", UpgradeKind = "status", Status = "胃袋", Amount = 1 });
		RefreshUi();
		Require(choicesRoot.GetChildren().OfType<Button>().Any(button => button.GetThemeStylebox("normal") is StyleBoxFlat { BorderWidthTop: >= 4, ShadowSize: > 0 }), "初始史莱姆升级没有使用 tooltip 风格背板。");

		engine.State.AwaitingReward = false;
		engine.State.RewardChoices.Clear();
		RefreshUi();
		Require(_handContainer is HandLayoutManager { HoverEnabled: true }, "奖励界面关闭后没有恢复手牌悬停。");
	}

	private static IEnumerable<T> DescendantsOfType<T>(Node root) where T : Node
	{
		foreach (var child in root.GetChildren())
		{
			if (child is T match)
				yield return match;
			foreach (var descendant in DescendantsOfType<T>(child))
				yield return descendant;
		}
	}

	private static void Require(bool condition, string message)
	{
		if (!condition)
			throw new InvalidOperationException(message);
	}

	private void RequireDeckOverlayUsesCardUi()
	{
		var overlayCards = _overlaysPanel.GetNode<GridContainer>("%DeckOverlayCards");
		Require(overlayCards.Columns == 5, "牌堆弹层应使用五列网格显示卡牌。");
		Require(
			overlayCards.GetThemeConstant("h_separation") == overlayCards.GetThemeConstant("v_separation"),
			"牌堆弹层卡牌横向与纵向间距应一致。"
		);
		var holder = overlayCards.GetChildren().OfType<CardHolder>().FirstOrDefault();
		Require(holder is { ClipContents: false, Card: not null }, "牌堆弹层没有使用不裁切的 CardHolder。");
		var card = holder!.Card!;
		Require(card.Size.IsEqualApprox(CardUI.BaseSize), "CardHolder 内部卡牌没有保持 356×492 基准尺寸。");
		Require(!DescendantsOfType<SubViewport>(card).Any(), "CardUI 不应再通过 SubViewport 渲染。");
		var description = card.GetNode<RichTextLabel>("%DescLabel");
		Require(!description.FitContent, "卡牌说明区不应通过 fit_content 改变卡牌高度。");

		var leadingRail = _overlaysPanel.GetNode<Control>("%DeckLeadingRail");
		var cardBand = _overlaysPanel.GetNode<ScrollContainer>("%DeckScroll");
		var scrollbarRail = _overlaysPanel.GetNode<Control>("%DeckScrollbarRail");
		Require(Mathf.IsEqualApprox(leadingRail.Size.X, scrollbarRail.Size.X), "牌堆弹层左右 1 栏宽度不一致。");
		Require(cardBand.Size.X > leadingRail.Size.X * 9.0f, "牌堆弹层中间卡牌区没有占据约 10 栏宽度。");
	}

	public CardInstance? PendingCard()
	{
		return _engine?.State.Hand.Cards.FirstOrDefault(card => card.InstanceId == _pendingCardInstanceId);
	}

	public Vector2? PendingCardAimOrigin()
	{
		return _pendingCardInstanceId >= 0
			? _handPanel.PendingCardAimOrigin(_pendingCardInstanceId)
			: null;
	}

	private void DropInvalidPendingCard()
	{
		if (_engine == null || _pendingCardInstanceId < 0)
			return;
		if (_engine.State.GameOver || _engine.State.AwaitingReward || PendingCard() == null)
		{
			_pendingCardInstanceId = -1;
			_pendingTargets.Clear();
			return;
		}
		_pendingTargets.RemoveAll(id => _engine.State.FindSlime(id) == null);
	}

	public void OpenDeckOverlay(string mode)
	{
		_deckOverlayMode = mode;
		HideKeywordTooltip();
		if (_rewardChoiceScreen.Visible)
			_rewardChoiceScreen.Visible = false;
		if (_engine != null)
			_overlaysPanel.OpenDeckOverlay(_engine.State);
		SyncModalInteractionState(true);
	}

	public void CloseDeckOverlay()
	{
		_overlaysPanel.CloseDeckOverlay();
		if (_engine?.State.AwaitingReward == true)
			_rewardChoiceScreen.Visible = true;
		SyncModalInteractionState();
	}

	private void SyncModalInteractionState(bool forceReset = false)
	{
		var modalOpen = IsModalOverlayOpen;
		_handPanel?.SetBackgroundInteractionEnabled(!modalOpen);
		if (modalOpen && (forceReset || !_modalOverlayWasOpen))
		{
			HideKeywordTooltip();
			_handPanel?.ResetHoverState();
			_topActions?.ResetHoverState();
		}
		_modalOverlayWasOpen = modalOpen;
	}

	public bool CardIsDisabled(GameState state, CardInstance card)
	{
		if (state.GameOver || state.AwaitingReward || state.Slimes.Count == 0)
			return true;
		if (state.PlaysThisRound >= state.MaxPlaysThisRound)
			return true;
		if (card.Name == "绿叶" && state.Hand.Count < 3)
			return true;
		return card.Definition.TargetMode == CardTargetMode.Pair && state.Slimes.Count < 2;
	}

	public static int CardTargetsNeeded(CardInstance card)
	{
		return card.Definition.TargetMode switch
		{
			CardTargetMode.Single or CardTargetMode.State => 1,
			CardTargetMode.Pair => 2,
			_ => 0
		};
	}

	public static string CardTargetLabel(CardTargetMode mode)
	{
		return mode switch
		{
			CardTargetMode.Single => "【指定目标】",
			CardTargetMode.Pair => "【A/B 两目标】",
			CardTargetMode.State => "【复制所选状态】",
			_ => "【全体/环境】"
		};
	}

	public static string CardTypeName(CardDefinition definition)
	{
		if (definition.IsHazard)
			return "负面";
		if (definition.HasTag("吞噬"))
			return "吞噬";
		if (definition.HasTag("分裂"))
			return "分裂";
		if (definition.HasTag("创造"))
			return "创造";
		if (definition.HasTag("增长"))
			return "增长";
		if (definition.HasTag("状态"))
			return "状态";
		return string.IsNullOrWhiteSpace(definition.Archetype) ? "实验" : definition.Archetype;
	}

	public string CardTooltip(CardInstance card)
	{
		var pieces = new List<string>
		{
			card.Name,
			card.Definition.Description,
			$"目标：{CardTargetLabel(card.Definition.TargetMode)}"
		};
		var tags = TagsText(card.Definition);
		if (!string.IsNullOrWhiteSpace(tags))
			pieces.Add($"tag：{tags}");
		pieces.Add(card.Definition.TargetMode == CardTargetMode.None ? "点击后立即打出。" : $"点击后需要选择 {CardTargetsNeeded(card)} 个目标。");
		return string.Join("\n", pieces);
	}

	public static string TagsText(CardDefinition definition)
	{
		return definition.Tags.Length == 0 ? "" : string.Join("、", definition.Tags);
	}

	public static string RewardStageDisplayName(string stage)
	{
		return stage switch
		{
			"random_event_result" => "随机事件",
			"gain" => "拿牌",
			"upgrade" => "升级",
			"remove" => "删牌",
			"shop" => "商店",
			"shop_remove" => "商店删牌",
			"slime_upgrade" => "初始强化",
			_ => "事件选择"
		};
	}

	private static IReadOnlyList<string> SplitCsv(string raw)
	{
		return raw.Split([',', '，'], StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
	}

	public static void Clear(Node node)
	{
		foreach (var child in node.GetChildren())
		{
			node.RemoveChild(child);
			child.QueueFree();
		}
	}

	public static string SlimeLetter(int index)
	{
		return index is >= 0 and < 26 ? ((char)('A' + index)).ToString() : $"#{index + 1}";
	}

	public static Vector2 SlimeSlot(int index)
	{
		if (index < SlimeSlots.Length)
			return SlimeSlots[index];
		var column = index % 4;
		var row = (index / 4) % 3;
		return new Vector2(0.23f + column * 0.18f, 0.32f + row * 0.18f);
	}
}
