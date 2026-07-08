using Godot;
using System;
using System.Linq;
using SlimeBottle.Runtime;

public partial class BottleField : Control, IUiPanel
{
	[Export] public PackedScene SlimeButtonScene { get; set; } = null!;

	private Main _main = null!;
	private Control _slimeContainer = null!;

	public Control SlimeContainer => _slimeContainer;

	public void InitializePanel(Main main)
	{
		_main = main;
		if (SlimeButtonScene == null)
			throw new InvalidOperationException("BottleField 需要在 tscn 中配置 SlimeButtonScene。");
		_slimeContainer = GetNode<Control>("%SlimeContainer");
	}

	public void Refresh(GameState state)
	{
		RefreshSlimeButtons(state);
	}

	private void RefreshSlimeButtons(GameState state)
	{
		Main.Clear(_slimeContainer);

		if (state.Slimes.Count == 0)
		{
			return;
		}

		var pendingCard = _main.PendingCard();
		var pendingTargetCount = pendingCard != null ? Main.CardTargetsNeeded(pendingCard) : 0;
		var isOrderedTargeting = pendingTargetCount > 1;
		var orderedSlimes = state.Slimes.OrderBy(slime => slime.Id).ToList();
		for (var index = 0; index < orderedSlimes.Count; index++)
		{
			var slime = orderedSlimes[index];
			var slimeId = slime.Id;
			var isInspectionSelected = pendingCard == null && state.SelectedSlimeId == slimeId;
			var pendingTargetIndex = pendingCard != null ? _main.PendingTargets.IndexOf(slimeId) : -1;
			var isPendingTarget = pendingTargetIndex >= 0;
			var letter = Main.SlimeLetter(index);
			var prefix = isPendingTarget
				? isOrderedTargeting ? $"已选{pendingTargetIndex + 1} " : "已选 "
				: pendingCard != null ? "目标 " : isInspectionSelected ? "查看 " : "";
			var button = SlimeButtonScene.Instantiate<Button>();
			var tooltip = KeywordGlossary.AppendSlimeTooltip(SlimeTooltip(slime, pendingCard != null, isPendingTarget, pendingTargetIndex == _main.PendingTargets.Count - 1), slime);
			button.Text = $"{prefix}{letter}   SIZE {Format(slime.Size)}\n{StatusText(slime)}";
			button.TooltipText = "";
			button.Modulate = pendingCard == null || isPendingTarget
				? Colors.White
				: new Color(1.08f, 1.16f, 1.08f, 1.0f);
			button.Disabled = state.GameOver || state.AwaitingReward;
			PlaceSlimeButton(button, index, slime);
			if (isOrderedTargeting && isPendingTarget)
				ApplyPendingTargetGlow(button, pendingTargetIndex);
			else if (isOrderedTargeting)
				ApplyTargetCandidateGlow(button);
			button.MouseEntered += () => _main.ShowKeywordTooltip(button, tooltip, true);
			button.MouseExited += () => _main.HideKeywordTooltip(button);
			button.Pressed += () => _main.OnSlimePressed(slimeId);
			_slimeContainer.AddChild(button);
		}
	}

	private static void PlaceSlimeButton(Button button, int index, SlimeState slime)
	{
		var slot = Main.SlimeSlot(index);
		var width = Mathf.Clamp(0.12f + (float)slime.Size * 0.012f, 0.105f, 0.21f);
		var height = Mathf.Clamp(width * 0.78f, 0.10f, 0.18f);
		button.AnchorLeft = Mathf.Clamp(slot.X - width * 0.5f, 0.02f, 0.94f);
		button.AnchorTop = Mathf.Clamp(slot.Y - height * 0.5f, 0.06f, 0.86f);
		button.AnchorRight = Mathf.Clamp(slot.X + width * 0.5f, 0.08f, 0.98f);
		button.AnchorBottom = Mathf.Clamp(slot.Y + height * 0.5f, 0.12f, 0.96f);
		button.OffsetLeft = 0;
		button.OffsetTop = 0;
		button.OffsetRight = 0;
		button.OffsetBottom = 0;
	}

	private static string StatusText(SlimeState slime)
	{
		if (slime.Statuses.Count == 0)
			return "无状态";
		return string.Join(" · ", slime.Statuses.OrderBy(entry => entry.Key, StringComparer.Ordinal).Select(entry => $"{entry.Key}{entry.Value}"));
	}

	private static void ApplyPendingTargetGlow(Button button, int targetIndex)
	{
		var accent = targetIndex == 0
			? new Color(0.45f, 1.0f, 0.78f, 1.0f)
			: new Color(0.95f, 0.82f, 0.38f, 1.0f);
		var glow = targetIndex == 0
			? new Color(0.18f, 0.98f, 0.72f, 0.46f)
			: new Color(1.0f, 0.80f, 0.28f, 0.44f);

			button.AddThemeStyleboxOverride("normal", BuildGlowStyle(button.GetThemeStylebox("normal"), accent, glow, UiTokens.Space.Md));
			button.AddThemeStyleboxOverride("hover", BuildGlowStyle(button.GetThemeStylebox("hover"), accent, glow, UiTokens.Space.Lg));
			button.AddThemeStyleboxOverride("pressed", BuildGlowStyle(button.GetThemeStylebox("pressed"), accent.Lightened(0.18f), glow, UiTokens.Space.Sm));
	}

	private static void ApplyTargetCandidateGlow(Button button)
	{
		var accent = new Color(0.68f, 0.94f, 1.0f, 0.86f);
		var glow = new Color(0.24f, 0.86f, 1.0f, 0.20f);

			button.AddThemeStyleboxOverride("normal", BuildGlowStyle(button.GetThemeStylebox("normal"), accent, glow, UiTokens.Space.Xs));
			button.AddThemeStyleboxOverride("hover", BuildGlowStyle(button.GetThemeStylebox("hover"), accent.Lightened(0.12f), glow, UiTokens.Space.Sm));
			button.AddThemeStyleboxOverride("pressed", BuildGlowStyle(button.GetThemeStylebox("pressed"), accent.Lightened(0.18f), glow, UiTokens.Space.Sm));
	}

	private static StyleBox BuildGlowStyle(StyleBox source, Color borderColor, Color shadowColor, int shadowSize)
	{
		if (source.Duplicate() is not StyleBoxFlat style)
			return source;

		style.BorderColor = borderColor;
		style.ShadowColor = shadowColor;
		style.ShadowSize = shadowSize;
			style.SetBorderWidthAll(UiTokens.Space.Xxs);
		return style;
	}

	private static string SlimeTooltip(SlimeState slime, bool isTargeting, bool isPendingTarget, bool isLastPendingTarget)
	{
		var suffix = "";
		if (isPendingTarget)
			suffix = isLastPendingTarget ? "\n\n再次左键：撤销上一步目标" : "\n\n需先撤销后续目标";
		else if (isTargeting)
			suffix = "\n\n左键：加入目标顺序";
		return $"史莱姆 #{slime.Id}\nsize {Format(slime.Size)}\n\n状态词条\n{StatusText(slime)}{suffix}";
	}

	private static string Format(double value)
	{
		return Math.Abs(value - Math.Round(value)) < 0.001 ? $"{value:0}" : $"{value:0.##}";
	}
}
