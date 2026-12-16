using System;
using System.Runtime.InteropServices;

namespace SuckingSimone
{
    internal static class NativeMethods
    {
        public const uint SHERB_NOCONFIRMATION = 0x1;
        public const uint SHERB_NOPROGRESSUI = 0x2;
        public const uint SHERB_NOSOUND = 0x4;

        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        public static extern int SHEmptyRecycleBin(IntPtr hwnd, string pszRootPath, uint dwFlags);

        [DllImport("dnsapi.dll", EntryPoint = "DnsFlushResolverCache")]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool DnsFlushResolverCache();

        // Natuurlijke tekstvergelijking zoals Verkenner ("bestand2" voor "bestand10", "1.9" voor "1.10")
        [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)]
        public static extern int StrCmpLogicalW(string a, string b);

        // Sorteerpijltje in een ListView-kolomkop
        public const int LVM_GETHEADER = 0x101F;
        public const int HDM_GETITEMW = 0x120B;
        public const int HDM_SETITEMW = 0x120C;
        public const int HDI_FORMAT = 0x4;
        public const int HDF_SORTDOWN = 0x200;
        public const int HDF_SORTUP = 0x400;

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct HDITEM
        {
            public int mask;
            public int cxy;
            public IntPtr pszText;
            public IntPtr hbm;
            public int cchTextMax;
            public int fmt;
            public IntPtr lParam;
            public int iImage;
            public int iOrder;
            public uint type;
            public IntPtr pvFilter;
            public uint state;
        }

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, ref HDITEM lParam);
    }
}
