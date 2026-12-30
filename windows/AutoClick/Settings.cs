using System.IO;
using System.Text.Json;
using System.Windows.Input;

namespace AutoClick;

public enum Speed { Low, Medium, Max, Custom }

public sealed record TargetApp(string Path, string Name)
{
    public bool IsSameApp(TargetApp? other) => string.Equals(Path, other?.Path, StringComparison.OrdinalIgnoreCase);
}

/// <summary>A virtual key plus RegisterHotKey modifier bits (Alt 1, Ctrl 2, Shift 4, Win 8).</summary>
public sealed record Shortcut(uint Key, uint Modifiers)
{
    public static readonly Shortcut Standard = new('C', 2 | 1);

    static readonly Dictionary<uint, string> Names = new()
    {
        [0x08] = "Backspace", [0x09] = "Tab", [0x0D] = "Enter", [0x1B] = "Esc", [0x20] = "Space",
        [0x21] = "PageUp", [0x22] = "PageDown", [0x23] = "End", [0x24] = "Home",
        [0x25] = "←", [0x26] = "↑", [0x27] = "→", [0x28] = "↓", [0x2D] = "Insert", [0x2E] = "Delete",
        [0xBA] = ";", [0xBB] = "=", [0xBC] = ",", [0xBD] = "-", [0xBE] = ".", [0xBF] = "/",
        [0xC0] = "`", [0xDB] = "[", [0xDC] = "\\", [0xDD] = "]", [0xDE] = "'",
    };

    static bool IsFunctionKey(uint key) => key is >= 0x70 and <= 0x87;

    public string Display
    {
        get
        {
            var parts = new List<string>();
            if ((Modifiers & 2) != 0) parts.Add("Ctrl");
            if ((Modifiers & 1) != 0) parts.Add("Alt");
            if ((Modifiers & 4) != 0) parts.Add("Shift");
            if ((Modifiers & 8) != 0) parts.Add("Win");
            // Letter and digit codes are the same on every layout, so a Thai layout still shows Latin letters.
            parts.Add(Names.TryGetValue(Key, out var name) ? name
                : IsFunctionKey(Key) ? $"F{Key - 0x6F}"
                : Key is >= '0' and <= '9' or >= 'A' and <= 'Z' ? ((char)Key).ToString()
                : KeyInterop.KeyFromVirtualKey((int)Key).ToString());
            return string.Join("+", parts);
        }
    }

    /// <summary>F-keys work alone; any other key needs Ctrl, Alt or Win so normal typing never triggers it.</summary>
    public static Shortcut? From(Key key, ModifierKeys modifiers)
    {
        var shortcut = new Shortcut((uint)KeyInterop.VirtualKeyFromKey(key), (uint)modifiers);
        return IsFunctionKey(shortcut.Key) || (shortcut.Modifiers & (1 | 2 | 8)) != 0 ? shortcut : null;
    }
}

public sealed class Settings
{
    public Speed Speed { get; set; } = Speed.Medium;
    public double CustomCps { get; set; } = 20;
    public ClickButton Button { get; set; }
    public bool IsDouble { get; set; }
    public bool OnlyTargets { get; set; }
    public List<TargetApp> Targets { get; set; } = [];
    public Shortcut Shortcut { get; set; } = Shortcut.Standard;

    static string FilePath => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "AutoClick", "settings.json");

    public static Settings Load()
    {
        try { return JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath)) ?? new(); }
        catch (Exception e) when (e is IOException or JsonException) { return new(); }
    }

    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
        File.WriteAllText(FilePath, JsonSerializer.Serialize(this));
    }
}
