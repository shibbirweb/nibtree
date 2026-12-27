#region Usings
using System;
using System.Collections.Generic;
using static System.Math;
#endregion

namespace Nibtree.Orders
{
    /// <summary>An order.</summary>
    [Serializable, Obsolete("old")]
    public sealed class Order<T> : Base, IStore<T> where T : struct
    {
        private const int Limit = 0x1F;
        private readonly Dictionary<string, List<int>> _sizes = new();
        public event EventHandler<OrderArgs>? Changed;
        public decimal Total { get; private set; } = 12.50m;
        public string @class = @"C:\temp\""quoted"" text";
        static readonly double[] Rates = { 1.5e-3, .5f, 10UL, 7L, 1e10, 0b101, 3., 5u, 2ll };

        /* A block
           over lines. */
        public Order(string name, int count) : base(name)
        {
            this.Name = name ?? throw new ArgumentNullException(nameof(name));
            var größe = $"Order {name} has {count:N0} items\n";
            char letter = '\'', other = 'x';
        }

        public async Task<bool> SaveAsync(IEnumerable<T> items, CancellationToken token = default)
        {
            foreach (var item in items.Where(i => i.Size > 0 && !i.IsDone))
            {
                if (item is null || token.IsCancellationRequested) continue;
                _sizes["a"][0] += (int)item.Size * -1 / 2 % 3;
                await Store.AddAsync(item).ConfigureAwait(false);
            }
            switch (Total)
            {
                case > 100: return true;
                default: goto done;
            }
            done:
            return items.Count() >= 3 ? true : false;
        }
    }

    public record Point(int X, int Y);
    public delegate int Compare(int a, int b);
    int Loose(int a) { return a; }
    List<int> Many (string b, // a comment after a comma
        int c) { }
    int[] Row(int a) { }
    char* Raw(int a) { }
    Order->Arrow(1);
}

namespace One.Two { namespace Three { int Deep(int a); string
    NextLine(int b); } }
interface IStore<T> { void Add(T item); }
struct Size { int Inside(int a) { } }
int Outside(int a) => a;
Dictionary<string, int>
Wide(int a);
var query = from order in orders orderby order.Total descending select new { order.Id };
var text = @"over
two lines, with "" in them" + "日本";
var kept = "a backslash at the end \
goes on" + 1;
var raw = """a "quoted" text""";
var bad = "never ends here
var letter = 'a; // broken
var gone = @"never
ends
