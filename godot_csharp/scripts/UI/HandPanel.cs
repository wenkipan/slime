using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Runtime;

public partial class HandPanel : Control, IUiPanel
{
	[Export] public PackedScene CardScene { get; set; } = null!;

	private Main _main = null!;
	private TextureButton _drawPileButton = null!;
	private Control _drawPileSlot = null!;
	private Label _drawPileCountLabel = null!;
	private HandLayoutManager _handLayoutManager = null!;
	private TextureButton _endRoundButton = null!;
	private TextureRect _endRoundShadow = null!;
	private Label _endRoundLabel = null!;
	private TextureButton _discardPileButton = null!;
	private Control _discardPileSlot = null!;
	private Label _discardPileCountLabel = null!;
	private string _drawPileTooltipText = "";
	private string _endRoundTooltipText = "";
	private string _discardPileTooltipText = "";
	private readonly Dictionary<int, CardUI> _cardsByInstanceId = [];
	private bool _backgroundInteractionEnabled = true;

	public Control HandContainer => _handLayoutManager;
	public BaseButton EndRoundButton => _endRoundButton;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (CardScene == null)
			throw new InvalidOperationException("HandPanel 需要在 tscn 中配置 CardScene。");
		_drawPileButton = GetNode<TextureButton>("%DrawPileButton");
		_drawPileCountLabel = GetNode<Label>("%DrawPileCountLabel");
		_handLayoutManager = GetNode<HandLayoutManager>("%HandContainer");
		_endRoundButton = GetNode<TextureButton>("%EndRoundButton");
		_endRoundShadow = GetNode<TextureRect>("%EndRoundShadow");
		_endRoundLabel = GetNode<Label>("%EndRoundLabel");
		_discardPileButton = GetNode<TextureButton>("%DiscardPileButton");
		_discardPileCountLabel = GetNode<Label>("%DiscardPileCountLabel");
		_drawPileSlot = (Control)_drawPileButton.GetParent();
		_discardPileSlot = (Control)_discardPileButton.GetParent();

		_endRoundButton.Pressed += () => _main.OnEndRoundPressed();
		_drawPileButton.Pressed += () => _main.OpenDeckOverlay("draw");
		_discardPileButton.Pressed += () => _main.OpenDeckOverlay("discard");
		UiHoverAnimator.BindRightTilt(_drawPileButton, _drawPileSlot);
		UiHoverAnimator.BindRightTilt(_discardPileButton, _discardPileSlot);
		UiHoverAnimator.BindTextScale(_endRoundButton, _endRoundLabel);
		_main.BindKeywordTooltip(_drawPileButton, () => _drawPileTooltipText);
		_main.BindKeywordTooltip(_endRoundButton, () => _endRoundTooltipText);
		_main.BindKeywordTooltip(_discardPileButton, () => _discardPileTooltipText, false);
	}

	public void Refresh(GameState state)
	{
		RefreshHandButtons(state);
	}

	public void SetBackgroundInteractionEnabled(bool enabled)
	{
		if (_backgroundInteractionEnabled == enabled)
		{
			_handLayoutManager.HoverEnabled = enabled;
			return;
		}

		_backgroundInteractionEnabled = enabled;
		_handLayoutManager.HoverEnabled = enabled;
		if (!enabled)
			ResetHoverState();
	}

	public void ResetHoverState()
	{
		_handLayoutManager.ClearHoverState();
		UiHoverAnimator.ResetRotation(_drawPileSlot);
		UiHoverAnimator.ResetRotation(_discardPileSlot);
		UiHoverAnimator.ResetScale(_endRoundLabel);
	}

	private void RefreshHandButtons(GameState state)
	{
		RefreshPileButtons(state);

		var pendingCard = _main.PendingCard();
		_handLayoutManager.SelectedCardInstanceId = pendingCard?.InstanceId ?? -1;
		if (pendingCard != null)
		{
			_endRoundLabel.Text = "取消选择";
			_endRoundTooltipText = $"取消选择\n取消 {pendingCard.Name} 的目标选择。\n右键也可取消，已选 {_main.PendingTargets.Count}/{Main.CardTargetsNeeded(pendingCard)}。";
			_endRoundButton.Disabled = state.GameOver;
		}
		else
		{
			_endRoundLabel.Text = state.AwaitingReward ? "等待事件" : "结束回合";
			_endRoundTooltipText = state.AwaitingReward ? "等待事件\n请在覆盖层选择事件或跳过。" : "结束回合\n弃掉剩余手牌，进入负面卡阶段。";
			_endRoundButton.Disabled = state.GameOver || state.AwaitingReward || state.Hand.Count == 0;
		}
		_endRoundButton.Modulate = _endRoundButton.Disabled ? new Color(1.0f, 1.0f, 1.0f, 0.45f) : Colors.White;
		_endRoundShadow.Modulate = _endRoundButton.Disabled ? new Color(1.0f, 1.0f, 1.0f, 0.45f) : Colors.White;
		if (_endRoundButton.Disabled)
			UiHoverAnimator.ResetScale(_endRoundLabel);

		var handCards = state.Hand.Cards.ToArray();
		var liveIds = new HashSet<int>();
		for (var index = 0; index < handCards.Length; index++)
		{
			var card = handCards[index];
			liveIds.Add(card.InstanceId);
			var isPending = pendingCard?.InstanceId == card.InstanceId;
			var disabled = _main.CardIsDisabled(state, card) || (pendingCard != null && !isPending);

			if (!_cardsByInstanceId.TryGetValue(card.InstanceId, out var cardNode))
			{
				cardNode = CardScene.Instantiate<CardUI>();
				_cardsByInstanceId[card.InstanceId] = cardNode;
				_handLayoutManager.AddChild(cardNode);

				cardNode.CardHovered += _handLayoutManager.OnCardHovered;
				cardNode.CardHovered += OnCardTooltipHovered;
				cardNode.CardButtonDown += _handLayoutManager.OnCardButtonDown;
				cardNode.CardButtonUp += _handLayoutManager.OnCardButtonUp;
				cardNode.CardPressed += (c) => _main.OnCardPressed(c.CardInstanceId);
			}

			cardNode.HandIndex = index;
			_handLayoutManager.MoveChild(cardNode, index);

			cardNode.Setup(card, isPending, disabled, KeywordGlossary.AppendCardTooltip(_main.CardTooltip(card), card.Definition));
		}

		foreach (var (instanceId, cardNode) in _cardsByInstanceId.ToArray())
		{
			if (liveIds.Contains(instanceId))
				continue;
			_cardsByInstanceId.Remove(instanceId);
			_handLayoutManager.RemoveChild(cardNode);
			cardNode.QueueFree();
		}

		// 生成完所有卡牌节点后，驱动 LayoutManager 进行邻边堆叠排版
		_handLayoutManager.UpdateCardLayout();
	}

	public Vector2? PendingCardAimOrigin(int instanceId)
	{
		return _cardsByInstanceId.TryGetValue(instanceId, out var cardNode)
			? cardNode.AimOriginGlobalPosition()
			: null;
	}

	private void OnCardTooltipHovered(CardUI card, bool isHovered)
	{
		if (isHovered)
			_main.ShowKeywordTooltip(card, card.HoverTooltipText, true);
		else
			_main.HideKeywordTooltip(card);
	}

	private void RefreshPileButtons(GameState state)
	{
		_drawPileCountLabel.Text = state.DrawPile.Count.ToString();
		_drawPileTooltipText = $"抽牌堆\n查看抽牌堆（{state.DrawPile.Count} 张）。";
		_drawPileButton.Disabled = false;

		_discardPileCountLabel.Text = state.DiscardPile.Count.ToString();
		_discardPileTooltipText = $"弃牌堆\n查看弃牌堆（{state.DiscardPile.Count} 张）。";
		_discardPileButton.Disabled = false;
	}
}
