// Written by `bun run ui:swift:words` from the web's language packages. Do not edit it by hand.

/// The words that languages always have, in the web's order: beside each other those of one kind.
enum NCodeOfferLists {
    static let typescript: [(kind: String, words: String)] = [
        ("keyword", """
            function for do while try if class import interface type enum break case const continue default delete \
            export extends false finally in instanceof let new return static super switch this throw true typeof var \
            yield declare implements private protected public
            """),
    ]

    static let javascript: [(kind: String, words: String)] = [
        ("keyword", """
            function for do while try if class import break case const continue default delete export extends false \
            finally in instanceof let new return static super switch this throw true typeof var yield
            """),
    ]

    static let go: [(kind: String, words: String)] = [
        ("keyword", """
            func var type const for select case switch if import interface struct chan map package go return break \
            continue goto fallthrough else defer range true false nil
            """),
    ]

    static let python: [(kind: String, words: String)] = [
        ("constant", """
            __annotations__ __builtins__ __debug__ __doc__ __import__ __name__ __loader__ __package__ __spec__ False \
            None True
            """),
        ("type", """
            ArithmeticError AssertionError AttributeError BaseException BlockingIOError BrokenPipeError BufferError \
            BytesWarning ChildProcessError ConnectionAbortedError ConnectionError ConnectionRefusedError \
            ConnectionResetError DeprecationWarning EOFError Ellipsis EncodingWarning EnvironmentError Exception \
            FileExistsError FileNotFoundError FloatingPointError FutureWarning GeneratorExit IOError ImportError \
            ImportWarning IndentationError IndexError InterruptedError IsADirectoryError KeyError KeyboardInterrupt \
            LookupError MemoryError ModuleNotFoundError NameError NotADirectoryError NotImplemented \
            NotImplementedError OSError OverflowError PendingDeprecationWarning PermissionError ProcessLookupError \
            RecursionError ReferenceError ResourceWarning RuntimeError RuntimeWarning StopAsyncIteration \
            StopIteration SyntaxError SyntaxWarning SystemError SystemExit TabError TimeoutError TypeError \
            UnboundLocalError UnicodeDecodeError UnicodeEncodeError UnicodeError UnicodeTranslateError UnicodeWarning \
            UserWarning ValueError Warning ZeroDivisionError
            """),
        ("class", """
            bool bytearray bytes classmethod complex float frozenset int list map memoryview object range set \
            staticmethod str super tuple type
            """),
        ("function", """
            abs aiter all anext any ascii bin breakpoint callable chr compile delattr dict dir divmod enumerate eval \
            exec exit filter format getattr globals hasattr hash help hex id input isinstance issubclass iter len \
            license locals max min next oct open ord pow print property quit repr reversed round setattr slice sorted \
            sum vars zip
            """),
        ("keyword", """
            def for while try if class import from
            """),
    ]

    static let sql: [(kind: String, words: String)] = [
        ("variable", """
            false true unknown null
            """),
        ("keyword", """
            absolute action add after all allocate alter and any are as asc assertion at authorization before begin \
            between both breadth by call cascade cascaded case cast catalog check close collate collation column \
            commit condition connect connection constraint constraints constructor continue corresponding count \
            create cross cube current current_date current_default_transform_group current_transform_group_for_type \
            current_path current_role current_time current_timestamp current_user cursor cycle data day deallocate \
            declare default deferrable deferred delete depth deref desc describe descriptor deterministic diagnostics \
            disconnect distinct do domain drop dynamic each else elseif end end-exec equals escape except exception \
            exec execute exists exit external fetch first for foreign found from free full function general get \
            global go goto grant group grouping handle having hold hour identity if immediate in indicator initially \
            inner inout input insert intersect into is isolation join key language last lateral leading leave left \
            level like limit local localtime localtimestamp locator loop map match method minute modifies module \
            month names natural nesting new next no none not of old on only open option or order ordinality out outer \
            output overlaps pad parameter partial path prepare preserve primary prior privileges procedure public \
            read reads recursive redo ref references referencing relative release repeat resignal restrict result \
            return returns revoke right role rollback rollup routine row rows savepoint schema scroll search second \
            section select session session_user set sets signal similar size some space specific specifictype sql \
            sqlexception sqlstate sqlwarning start state static system_user table temporary then timezone_hour \
            timezone_minute to trailing transaction translation treat trigger under undo union unique unnest until \
            update usage user using value values view when whenever where while with without work write year zone
            """),
        ("type", """
            array binary bit boolean char character clob date decimal double float int integer interval large \
            national nchar nclob numeric object precision real smallint time timestamp varchar varying
            """),
    ]

    static let kotlin: [(kind: String, words: String)] = [
        ("", """
            package as typealias class interface this super val operator var fun for is in This throw return \
            annotation break continue object if else while do try when !in !is as? file import where by get set \
            abstract enum open inner override private public internal protected catch finally out final vararg \
            reified dynamic companion constructor init sealed field property receiver param sparam lateinit data \
            inline noinline tailrec external crossinline const infix suspend actual expect setparam Boolean Byte \
            Character CharSequence Class ClassLoader Cloneable Comparable Compiler Double Exception Float Integer \
            Long Math Number Object Package Pair Process Runtime Runnable SecurityManager Short StackTraceElement \
            StrictMath String StringBuffer System Thread ThreadGroup ThreadLocal Throwable Triple Void Annotation Any \
            BooleanArray ByteArray Char CharArray DeprecationLevel DoubleArray Enum FloatArray Function Int IntArray \
            Lazy LazyThreadSafetyMode LongArray Nothing ShortArray Unit true false null this
            """),
    ]

    static let csharp: [(kind: String, words: String)] = [
        ("", """
            abstract as async await base break case catch checked class const continue default delegate do else enum \
            event explicit extern finally fixed for foreach goto if implicit in init interface internal is lock \
            namespace new operator out override params private protected public readonly record ref required return \
            sealed sizeof stackalloc static struct switch this throw try typeof unchecked unsafe using virtual void \
            volatile while add alias ascending descending dynamic from get global group into join let orderby partial \
            remove select set value var yield Action Boolean Byte Char DateTime DateTimeOffset Decimal Double Func \
            Guid Int16 Int32 Int64 Object SByte Single String Task TimeSpan UInt16 UInt32 UInt64 bool byte char \
            decimal double short int long object sbyte float string ushort uint ulong true false null
            """),
    ]

    static let ruby: [(kind: String, words: String)] = [
        ("", """
            alias and BEGIN begin break case class def defined? do else elsif END end ensure false for if in module \
            next not or redo rescue retry return self super then true undef unless until when while yield nil raise \
            throw catch fail loop callcc caller lambda proc public protected private require load require_relative \
            extend autoload __END__ __FILE__ __LINE__ __dir__
            """),
    ]

    static let shell: [(kind: String, words: String)] = [
        ("", """
            true false if then do else elif while until for in esac fi fin fil done exit set unset export function ab \
            awk bash beep cat cc cd chown chmod chroot clear cp curl cut diff echo find gawk gcc get git grep hg kill \
            killall ln ls make mkdir openssl mv nc nl node npm ping ps restart rm rmdir sed service sh shopt shred \
            source sort sleep ssh start stop su sudo svn tee telnet top touch vi vim wall wc wget who write yes zsh
            """),
    ]
}
