namespace SlimeBottle.Content;

public static class CsvRows
{
	public static List<string[]> Parse(string text)
	{
		var rows = new List<string[]>();
		using var reader = new StringReader(text);
		while (reader.ReadLine() is { } line)
		{
			if (string.IsNullOrWhiteSpace(line))
				continue;
			rows.Add(ParseLine(line).ToArray());
		}

		return rows;
	}

	private static List<string> ParseLine(string line)
	{
		var fields = new List<string>();
		var field = new System.Text.StringBuilder();
		var quoted = false;

		for (var i = 0; i < line.Length; i++)
		{
			var ch = line[i];
			if (ch == '"')
			{
				if (quoted && i + 1 < line.Length && line[i + 1] == '"')
				{
					field.Append('"');
					i++;
				}
				else
				{
					quoted = !quoted;
				}
				continue;
			}

			if (ch == ',' && !quoted)
			{
				fields.Add(field.ToString().Trim());
				field.Clear();
				continue;
			}

			field.Append(ch);
		}

		fields.Add(field.ToString().Trim());
		return fields;
	}
}
