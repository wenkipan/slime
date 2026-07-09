namespace SlimeBottle.Runtime;

public sealed class CardPileState
{
	public CardPileState(string name)
	{
		Name = name;
	}

	public string Name { get; }
	public List<CardInstance> Cards { get; } = [];

	public int Count => Cards.Count;

	public CardInstance? DrawTop()
	{
		if (Cards.Count == 0)
			return null;

		var card = Cards[0];
		Cards.RemoveAt(0);
		return card;
	}

	public CardInstance? RemoveFirstByName(string cardName)
	{
		var index = Cards.FindIndex(card => card.Name == cardName);
		if (index < 0)
			return null;

		var card = Cards[index];
		Cards.RemoveAt(index);
		return card;
	}

	public void AddTop(CardInstance card)
	{
		Cards.Insert(0, card);
	}

	public void AddBottom(CardInstance card)
	{
		Cards.Add(card);
	}

	public List<string> Names()
	{
		return Cards.Select(card => card.SerializedName).ToList();
	}

	public List<CardInstance> RemoveWhere(Func<CardInstance, bool> predicate)
	{
		var removed = new List<CardInstance>();
		for (var i = Cards.Count - 1; i >= 0; i--)
		{
			if (!predicate(Cards[i]))
				continue;
			removed.Add(Cards[i]);
			Cards.RemoveAt(i);
		}
		removed.Reverse();
		return removed;
	}
}
