using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace AutoClick;

static class Native
{
    [StructLayout(LayoutKind.Sequential)]
    public struct MouseInput { public int X, Y; public uint Data, Flags, Time; public nint ExtraInfo; }

    /// <summary>INPUT with only the mouse member, which is the largest of the union.</summary>
    [StructLayout(LayoutKind.Sequential)]
    public struct Input { public uint Type; public MouseInput Mouse; }

    [StructLayout(LayoutKind.Sequential)]
    public struct Margins { public int Left, Right, Top, Bottom; }

    public delegate void WinEventProc(nint hook, uint ev, nint hwnd, int obj, int child, uint thread, uint time);
    delegate bool EnumProc(nint hwnd, nint param);

    [DllImport("user32")] public static extern uint SendInput(uint count, Input[] inputs, int size);
    [DllImport("user32")] public static extern short GetAsyncKeyState(int key);
    [DllImport("user32")] public static extern int GetSystemMetrics(int index);
    [DllImport("user32")] public static extern nint GetMessageExtraInfo();
    [DllImport("user32")] public static extern bool RegisterHotKey(nint hwnd, int id, uint modifiers, uint key);
    [DllImport("user32")] public static extern bool UnregisterHotKey(nint hwnd, int id);
    [DllImport("user32")] public static extern nint GetForegroundWindow();
    [DllImport("user32")] public static extern bool SetForegroundWindow(nint hwnd);
    [DllImport("user32")] public static extern nint SetWinEventHook(uint min, uint max, nint module, WinEventProc proc, uint process, uint thread, uint flags);
    [DllImport("user32")] public static extern bool SetWindowPos(nint hwnd, nint after, int x, int y, int w, int h, uint flags);
    [DllImport("user32", EntryPoint = "GetWindowLongPtrW")] public static extern nint GetWindowLong(nint hwnd, int index);
    [DllImport("user32", EntryPoint = "SetWindowLongPtrW")] public static extern nint SetWindowLong(nint hwnd, int index, nint value);
    [DllImport("user32")] static extern uint GetWindowThreadProcessId(nint hwnd, out uint process);
    [DllImport("user32")] static extern bool EnumChildWindows(nint hwnd, EnumProc proc, nint param);
    [DllImport("kernel32")] static extern nint OpenProcess(uint access, bool inherit, uint process);
    [DllImport("kernel32")] static extern bool CloseHandle(nint handle);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(nint process, uint flags, StringBuilder path, ref uint size);
    [DllImport("kernel32")] public static extern nint CreateWaitableTimerExW(nint attributes, nint name, uint flags, uint access);
    [DllImport("kernel32")] public static extern bool SetWaitableTimer(nint timer, in long due, int period, nint routine, nint arg, bool resume);
    [DllImport("dwmapi")] public static extern int DwmSetWindowAttribute(nint hwnd, int attribute, in int value, int size);
    [DllImport("dwmapi")] public static extern int DwmExtendFrameIntoClientArea(nint hwnd, in Margins margins);

    /// <summary>The program that owns a window. Store apps share one host process, so look inside it.</summary>
    public static TargetApp? AppOf(nint hwnd)
    {
        if (hwnd == 0) return null;
        GetWindowThreadProcessId(hwnd, out var process);
        var path = PathOf(process);
        if (path is null) return new TargetApp($"pid:{process}", "แอปอื่น");
        if (Path.GetFileName(path).Equals("ApplicationFrameHost.exe", StringComparison.OrdinalIgnoreCase))
        {
            EnumChildWindows(hwnd, (child, _) =>
            {
                GetWindowThreadProcessId(child, out var inner);
                if (inner == process || PathOf(inner) is not { } innerPath) return true;
                path = innerPath;
                return false;
            }, 0);
        }
        return AppAt(path);
    }

    public static TargetApp AppAt(string path)
    {
        string? name = null;
        try { name = FileVersionInfo.GetVersionInfo(path).FileDescription; } catch (FileNotFoundException) { }
        return new TargetApp(path, string.IsNullOrWhiteSpace(name) ? Path.GetFileNameWithoutExtension(path) : name.Trim());
    }

    static string? PathOf(uint process)
    {
        var handle = OpenProcess(0x1000 /* query limited information */, false, process);
        if (handle == 0) return null;
        var path = new StringBuilder(1024);
        var size = (uint)path.Capacity;
        var ok = QueryFullProcessImageNameW(handle, 0, path, ref size);
        CloseHandle(handle);
        return ok ? path.ToString() : null;
    }
}
