using Godot;
using System;
using System.Collections.Generic;
using System.Linq;
using SlimeBottle.Runtime;

public partial class HandPanel : Control, IUiPanel
{
	[Export] public PackedScene CardScene { get; set; } = null!;

	private Main _main = null!;
	private Button _drawPileButton = null!;
	private HandLayoutManager _handLayoutManager = null!;
	private Button _endRoundButton = null!;
	private Button _discardPileButton = null!;
	private readonly Dictionary<int, CardUI> _cardsByInstanceId = [];

	public Control HandContainer => _handLayoutManager;
	public Button EndRoundButton => _endRoundButton;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (CardScene == null)
			throw new InvalidOperationException("HandPanel 需要在 tscn 中配置 CardScene。");
		_drawPileButton = GetNode<Button>("%DrawPileButton");
		_handLayoutManager = GetNode<HandLayoutManager>("%HandContainer");
		_endRoundButton = GetNode<Button>("%EndRoundButton");
		_discardPileButton = GetNode<Button>("%DiscardPileButton");

		_endRoundButton.Pressed += () => _main.OnEndRoundPressed();
		_drawPileButton.Pressed += () => _main.OpenDeckOverlay("draw");
		_discardPileButton.Pressed += () => _main.OpenDeckOverlay("discard");
	}

	public void Refresh(GameState state)
	{
		RefreshHandButtons(state);
	}

	private void RefreshHandButtons(GameState state)
	{
		RefreshPileButtons(state);

		var pendingCard = _main.PendingCard();
		_handLayoutManager.SelectedCardInstanceId = pendingCard?.InstanceId ?? -1;
		if (pendingCard != null)
		{
			_endRoundButton.Text = "取消选择";
			_endRoundButton.TooltipText = $"取消 {pendingCard.Name} 的目标选择（右键也可取消，已选 {_main.PendingTargets.Count}/{Main.CardTargetsNeeded(pendingCard)}）";
			_endRoundButton.Disabled = state.GameOver;
		}
		else
		{
			_endRoundButton.Text = state.AwaitingReward ? "等待事件" : "结束回合";
			_endRoundButton.TooltipText = state.AwaitingReward ? "请在覆盖层选择事件或跳过" : "弃掉剩余手牌，进入负面卡阶段";
			_endRoundButton.Disabled = state.GameOver || state.AwaitingReward || state.Hand.Count == 0;
		}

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
		_drawPileButton.Text = $"抽牌堆\n{state.DrawPile.Count}";
		_drawPileButton.TooltipText = $"查看抽牌堆（{state.DrawPile.Count} 张）";
		_drawPileButton.Disabled = false;

		_discardPileButton.Text = $"弃牌堆\n{state.DiscardPile.Count}";
		_discardPileButton.TooltipText = $"查看弃牌堆（{state.DiscardPile.Count} 张）";
		_discardPileButton.Disabled = false;
	}
}
