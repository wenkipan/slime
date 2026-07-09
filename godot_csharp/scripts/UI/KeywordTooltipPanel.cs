using Godot;
using System;
using System.Collections.Generic;
using System.Linq;

public partial class KeywordTooltipPanel : PanelContainer
{
	private static readonly string GlossaryHeader = $"{KeywordGlossary.TooltipGlossaryHeader}\n";

	[Export] public PackedScene EntryScene { get; set; } = null!;

	private Control _primaryColumn = null!;
	private Control _columnDivider = null!;
	private Control _glossaryColumn = null!;
	private Label _titleLabel = null!;
	private Label _bodyLabel = null!;
	private VBoxContainer _entriesColumn = null!;

	public int GlossaryEntryCount => _entriesColumn?.GetChildCount() ?? 0;
	public bool GlossaryColumnVisible => _glossaryColumn?.Visible ?? false;

	public override void _Ready()
	{
		_primaryColumn = GetNode<Control>("OuterMargin/Columns/PrimaryColumn");
		_columnDivider = GetNode<Control>("OuterMargin/Columns/ColumnDivider");
		_glossaryColumn = GetNode<Control>("OuterMargin/Columns/GlossaryColumn");
		_titleLabel = GetNode<Label>("OuterMargin/Columns/PrimaryColumn/TitleLabel");
		_bodyLabel = GetNode<Label>("OuterMargin/Columns/PrimaryColumn/BodyLabel");
		_entriesColumn = GetNode<VBoxContainer>("OuterMargin/Columns/GlossaryColumn/EntriesColumn");

		_primaryColumn.CustomMinimumSize = new Vector2(UiTokens.Size.TooltipPrimaryWidth, 0.0f);
		_glossaryColumn.CustomMinimumSize = new Vector2(UiTokens.Size.TooltipGlossaryWidth, 0.0f);
		EntryScene ??= GD.Load<PackedScene>("res://scenes/ui/keyword_tooltip_entry.tscn");
	}

	public void SetContent(string text)
	{
		var parts = ParseTooltipText(text);
		_titleLabel.Text = parts.Title;
		_bodyLabel.Text = parts.Body;
		_bodyLabel.Visible = !string.IsNullOrWhiteSpace(parts.Body);

		Main.Clear(_entriesColumn);
		foreach (var (entry, index) in parts.Entries.Select((entry, index) => (entry, index)))
		{
			var entryNode = EntryScene.Instantiate<KeywordTooltipEntry>();
			_entriesColumn.AddChild(entryNode);
			entryNode.SetEntry(entry.Term, entry.Definition, index);
		}

		var hasGlossary = parts.Entries.Count > 0;
		_primaryColumn.CustomMinimumSize = new Vector2(hasGlossary ? UiTokens.Size.TooltipPrimaryWidth : UiTokens.Size.TooltipWidth, 0.0f);
		_columnDivider.Visible = hasGlossary;
		_glossaryColumn.Visible = hasGlossary;
		UpdateMinimumSize();
	}

	private static TooltipParts ParseTooltipText(string rawText)
	{
		var normalized = rawText.Replace("\r\n", "\n", StringComparison.Ordinal).Trim();
		var baseText = normalized;
		var glossaryText = "";
		var headerIndex = normalized.IndexOf(GlossaryHeader, StringComparison.Ordinal);
		if (headerIndex >= 0)
		{
			var baseEnd = headerIndex;
			while (baseEnd > 0 && normalized[baseEnd - 1] == '\n')
				baseEnd--;
			baseText = normalized[..baseEnd].Trim();
			glossaryText = normalized[(headerIndex + GlossaryHeader.Length)..].Trim();
		}

		var (title, body) = SplitPrimaryText(baseText);
		return new TooltipParts(title, body, ParseGlossaryEntries(glossaryText));
	}

	private static (string Title, string Body) SplitPrimaryText(string text)
	{
		var lines = text.Split('\n')
			.Select(line => line.TrimEnd())
			.SkipWhile(string.IsNullOrWhiteSpace)
			.ToList();
		if (lines.Count == 0)
			return ("说明", "");

		var title = lines[0].Trim();
		var body = string.Join("\n", lines.Skip(1)).Trim();
		return (title, body);
	}

	private static IReadOnlyList<GlossaryEntry> ParseGlossaryEntries(string text)
	{
		if (string.IsNullOrWhiteSpace(text))
			return [];

		var entries = new List<GlossaryEntry>();
		foreach (var rawLine in text.Split('\n'))
		{
			var line = rawLine.Trim();
			if (line.Length == 0)
				continue;

			var separator = line.IndexOf('：');
			if (separator < 0)
				separator = line.IndexOf(':');
			if (separator < 0)
			{
				entries.Add(new GlossaryEntry(line, ""));
				continue;
			}

			var term = line[..separator].Trim();
			var definition = line[(separator + 1)..].Trim();
			if (!string.IsNullOrWhiteSpace(term))
				entries.Add(new GlossaryEntry(term, definition));
		}
		return entries;
	}

	private readonly record struct GlossaryEntry(string Term, string Definition);
	private readonly record struct TooltipParts(string Title, string Body, IReadOnlyList<GlossaryEntry> Entries);
}
