using System;
using System.Collections.Generic;
using System.IO;
using System.Windows.Forms;

namespace Sammly.KeySwitch;

internal sealed class ClipboardSnapshot
{
    internal uint InitialSequence { get; }
    internal Dictionary<string, object> Formats { get; }

    internal ClipboardSnapshot(uint seq, Dictionary<string, object> formats)
    {
        InitialSequence = seq;
        Formats = formats;
    }
}

internal static class ClipboardManager
{
    private static readonly string[] ProtectedFormats =
    {
        "ExcludeClipboardContentFromMonitorProcessing",
        "ClipboardMonitorIgnore",
        "CanIncludeInClipboardHistory",
        "CanUploadToCloudClipboard"
    };

    private static readonly string[] AllowedFormats =
    {
        DataFormats.UnicodeText,
        DataFormats.Text,
        DataFormats.Html,
        DataFormats.Rtf
    };

    internal static ClipboardSnapshot? Snapshot(bool automaticOnly)
    {
        try
        {
            uint seq = Native.GetClipboardSequenceNumber();
            var dataObj = Clipboard.GetDataObject();
            if (dataObj == null) return new ClipboardSnapshot(seq, new());

            var formats = dataObj.GetFormats(false);
            foreach (string fmt in formats)
            {
                if (fmt.Equals("ExcludeClipboardContentFromMonitorProcessing", StringComparison.OrdinalIgnoreCase) ||
                    fmt.Equals("ClipboardMonitorIgnore", StringComparison.OrdinalIgnoreCase))
                {
                    return null;
                }
                if (fmt.Equals("CanIncludeInClipboardHistory", StringComparison.OrdinalIgnoreCase) &&
                    dataObj.GetData(fmt, false) is MemoryStream ms && ms.Length >= 4)
                {
                    byte[] buf = ms.ToArray();
                    if (BitConverter.ToInt32(buf, 0) == 0) return null;
                }
            }

            int limit = automaticOnly ? 2 * 1024 * 1024 : 16 * 1024 * 1024;
            int total = 0;
            var saved = new Dictionary<string, object>(StringComparer.Ordinal);

            foreach (string fmt in AllowedFormats)
            {
                if (!dataObj.GetDataPresent(fmt, false)) continue;
                var val = dataObj.GetData(fmt, false);
                if (val is string s)
                {
                    int bytes = s.Length * 2;
                    if (bytes > limit - total) return null;
                    total += bytes;
                    saved[fmt] = s;
                }
            }

            if (Native.GetClipboardSequenceNumber() != seq) return null;
            return new ClipboardSnapshot(seq, saved);
        }
        catch
        {
            return null;
        }
    }

    internal static uint? WriteTemporaryText(string text, uint expectedSequence)
    {
        try
        {
            if (Native.GetClipboardSequenceNumber() != expectedSequence) return null;
            Clipboard.SetDataObject(text, true, 6, 30);
            return Native.GetClipboardSequenceNumber();
        }
        catch
        {
            return null;
        }
    }

    internal static void RestoreIfUnchanged(ClipboardSnapshot snapshot, uint ownSequence, string? expectedTemporaryText = null)
    {
        try
        {
            uint currentSeq = Native.GetClipboardSequenceNumber();
            bool unchanged = currentSeq == ownSequence;
            if (!unchanged && expectedTemporaryText != null)
            {
                try
                {
                    if (Clipboard.ContainsText() && Clipboard.GetText() == expectedTemporaryText)
                    {
                        unchanged = true;
                    }
                }
                catch { }
            }
            if (!unchanged) return;
            if (snapshot.Formats.Count == 0)
            {
                Clipboard.Clear();
                return;
            }
            var dataObj = new DataObject();
            foreach (var kv in snapshot.Formats)
            {
                dataObj.SetData(kv.Key, kv.Value);
            }
            Clipboard.SetDataObject(dataObj, true, 12, 40);
        }
        catch
        {
            // Best effort restore; never throw on exit/cleanup.
        }
    }
}
