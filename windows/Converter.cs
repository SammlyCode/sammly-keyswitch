using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.Json;

namespace Sammly.KeySwitch;

internal sealed class KeyboardConverter
{
    internal enum Direction { Arabic, English }
    internal record Result(string Text, Direction Target);
    private readonly Dictionary<string,string> forward;
    private readonly Dictionary<string,string> reverse = new(StringComparer.Ordinal);
    internal KeyboardConverter(string json)
    {
        forward = JsonSerializer.Deserialize<Dictionary<string,string>>(json) ?? throw new InvalidOperationException("Invalid layout");
        foreach (var p in forward.OrderBy(p => p.Key, StringComparer.Ordinal))
            if (p.Value.Any(c => c > 127)) reverse[p.Value] = p.Key;
        foreach (var p in new Dictionary<string,string> { ["ﻻ"]="b",["ﻷ"]="G",["ﻹ"]="T",["ﻵ"]="B",["ﻼ"]="b",["ﻸ"]="G",["ﻺ"]="T",["ﻶ"]="B" }) reverse[p.Key]=p.Value;
        for (int n=0; n<10; n++) reverse[((char)(0x660+n)).ToString()] = n.ToString(System.Globalization.CultureInfo.InvariantCulture);
    }
    internal Result? Convert(string text)
    {
        if (text.Length is 0 or >4096 || text.Any(c => c<32 && c!='\t' && c!='\r' && c!='\n')) return null;
        bool latin=text.Any(c => c is >= 'A' and <= 'Z' or >= 'a' and <= 'z');
        bool arabic=text.Any(c => c is >= '\u0600' and <= '\u06ff' or >= '\ufe70' and <= '\ufefc');
        if (latin == arabic) return null;
        var dict=arabic ? reverse : forward;
        var output=new StringBuilder(text.Length);
        for (int i=0;i<text.Length;i++) {
            if (arabic && i+1<text.Length && dict.TryGetValue(text.Substring(i,2),out var pair)) { output.Append(pair);i++;continue; }
            string single=text[i].ToString(); output.Append(dict.TryGetValue(single,out var mapped)?mapped:single);
        }
        var result=output.ToString();return result==text?null:new(result,arabic?Direction.English:Direction.Arabic);
    }
}
