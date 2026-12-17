using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace SuckingSimone
{
    /// <summary>Een map in de schijfanalyse, met de totalen van alles eronder.</summary>
    internal sealed class DirNode
    {
        public string Name;
        public string Path;
        public DirNode Parent;
        public List<DirNode> Children = new List<DirNode>();
        public long Size;          // alles eronder, in bytes
        public long OwnSize;       // alleen de bestanden direct in deze map
        public long Files;         // aantal bestanden eronder
        public long Dirs;          // aantal mappen eronder
        public int OwnFiles;
        public DateTime Modified;  // laatst gewijzigde bestand eronder
        public bool Denied;        // (deels) niet toegankelijk

        public double PercentOfParent => Parent == null || Parent.Size <= 0 ? 100 : 100.0 * Size / Parent.Size;

        /// <summary>Haalt een stuk weg (na verwijderen) en werkt de totalen naar boven toe bij.</summary>
        public void Subtract(long size, long files, long dirs)
        {
            for (var n = this; n != null; n = n.Parent)
            {
                n.Size -= size;
                n.Files -= files;
                n.Dirs -= dirs;
            }
        }

        public void Resort()
        {
            Children.Sort((a, b) => b.Size.CompareTo(a.Size));
        }
    }

    internal sealed class BigFile
    {
        public string Path;
        public long Size;
        public DateTime Modified;
        public string Name => System.IO.Path.GetFileName(Path);
        public string Extension => System.IO.Path.GetExtension(Path);
        public string Folder => System.IO.Path.GetDirectoryName(Path);
    }

    /// <summary>
    /// Scant een map of hele schijf naar een boom van DirNodes (zoals TreeSize). Junctions en symlinks
    /// worden overgeslagen, zodat niets dubbel telt. De bovenste lagen worden parallel gescand.
    /// </summary>
    internal sealed class DiskScanner
    {
        public const long BigFileMin = 1024 * 1024;

        private sealed class Local
        {
            public readonly Dictionary<string, long[]> Ext = new Dictionary<string, long[]>(StringComparer.OrdinalIgnoreCase);
            public readonly List<BigFile> Big = new List<BigFile>();
        }

        private readonly Func<bool> cancelled;
        private readonly ThreadLocal<Local> local = new ThreadLocal<Local>(() => new Local(), true);
        private long files, bytes, deniedDirs;

        // Voortgang, mag vanaf elke thread gelezen worden
        public long FilesSeen => Interlocked.Read(ref files);
        public long BytesSeen => Interlocked.Read(ref bytes);
        public long DeniedDirs => Interlocked.Read(ref deniedDirs);
        public volatile string Current = "";

        // Resultaat
        public DirNode Root { get; private set; }
        public Dictionary<string, long[]> Extensions { get; } = new Dictionary<string, long[]>(StringComparer.OrdinalIgnoreCase);  // extensie -> { aantal, bytes }
        public List<BigFile> BigFiles { get; private set; } = new List<BigFile>();

        public DiskScanner(Func<bool> cancelled) { this.cancelled = cancelled; }

        public DirNode Scan(string root)
        {
            var di = new DirectoryInfo(root);
            Root = new DirNode { Name = di.Name, Path = di.FullName };
            ScanDir(Root, 0);
            foreach (var l in local.Values)
            {
                foreach (var kv in l.Ext)
                {
                    if (!Extensions.TryGetValue(kv.Key, out long[] st)) Extensions[kv.Key] = st = new long[2];
                    st[0] += kv.Value[0];
                    st[1] += kv.Value[1];
                }
                BigFiles.AddRange(l.Big);
            }
            BigFiles = BigFiles.OrderByDescending(b => b.Size).ToList();
            local.Dispose();
            return Root;
        }

        private void ScanDir(DirNode node, int depth)
        {
            if (cancelled()) return;
            Current = node.Path;
            var me = local.Value;
            try
            {
                foreach (var fsi in new DirectoryInfo(node.Path).EnumerateFileSystemInfos())
                {
                    var attr = fsi.Attributes;
                    if ((attr & FileAttributes.Directory) != 0)
                    {
                        if ((attr & FileAttributes.ReparsePoint) != 0) continue;   // junction / symlink
                        node.Children.Add(new DirNode { Name = fsi.Name, Path = fsi.FullName, Parent = node });
                        continue;
                    }
                    long len = ((FileInfo)fsi).Length;
                    DateTime mod = fsi.LastWriteTime;
                    node.OwnSize += len;
                    node.OwnFiles++;
                    if (mod > node.Modified) node.Modified = mod;
                    Interlocked.Increment(ref files);
                    Interlocked.Add(ref bytes, len);

                    string ext = fsi.Extension;
                    if (!me.Ext.TryGetValue(ext, out long[] st)) me.Ext[ext] = st = new long[2];
                    st[0]++;
                    st[1] += len;
                    if (len >= BigFileMin) me.Big.Add(new BigFile { Path = fsi.FullName, Size = len, Modified = mod });
                }
            }
            catch (Exception)
            {
                node.Denied = true;
                Interlocked.Increment(ref deniedDirs);
            }

            // Bovenste lagen parallel: op een SSD scheelt dat veel tijd. Dieper gaat het per thread verder.
            if (depth < 3 && node.Children.Count > 1)
                Parallel.ForEach(node.Children, new ParallelOptions { MaxDegreeOfParallelism = Math.Max(2, Environment.ProcessorCount) }, c => ScanDir(c, depth + 1));
            else
                foreach (var c in node.Children) ScanDir(c, depth + 1);

            long size = node.OwnSize, nf = node.OwnFiles, nd = node.Children.Count;
            DateTime m = node.Modified;
            foreach (var c in node.Children)
            {
                size += c.Size;
                nf += c.Files;
                nd += c.Dirs;
                if (c.Modified > m) m = c.Modified;
            }
            node.Size = size;
            node.Files = nf;
            node.Dirs = nd;
            node.Modified = m;
            node.Resort();
        }
    }
}
