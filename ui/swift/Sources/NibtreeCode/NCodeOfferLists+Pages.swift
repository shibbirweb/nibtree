// Written by `bun run ui:swift:words` from the web's language packages. Do not edit it by hand.

/// The words that languages always have, in the web's order: beside each other those of one kind.
extension NCodeOfferLists {
    static let cssProperties: [(kind: String, words: String)] = [
        ("property", """
            accent-color additive-symbols align-content align-items align-self alignment-baseline all anchor-name \
            anchor-scope animation animation-composition animation-delay animation-direction animation-duration \
            animation-fill-mode animation-iteration-count animation-name animation-play-state animation-range \
            animation-range-end animation-range-start animation-timeline animation-timing-function animation-trigger \
            app-region appearance ascent-override aspect-ratio backdrop-filter backface-visibility background \
            background-attachment background-blend-mode background-clip background-color background-image \
            background-origin background-position background-position-x background-position-y background-repeat \
            background-size base-palette base-url baseline-shift baseline-source block-ellipsis block-size border \
            border-block border-block-color border-block-end border-block-end-color border-block-end-style \
            border-block-end-width border-block-start border-block-start-color border-block-start-style \
            border-block-start-width border-block-style border-block-width border-bottom border-bottom-color \
            border-bottom-left-radius border-bottom-right-radius border-bottom-style border-bottom-width \
            border-collapse border-color border-end-end-radius border-end-start-radius border-image \
            border-image-outset border-image-repeat border-image-slice border-image-source border-image-width \
            border-inline border-inline-color border-inline-end border-inline-end-color border-inline-end-style \
            border-inline-end-width border-inline-start border-inline-start-color border-inline-start-style \
            border-inline-start-width border-inline-style border-inline-width border-left border-left-color \
            border-left-style border-left-width border-radius border-right border-right-color border-right-style \
            border-right-width border-shape border-spacing border-start-end-radius border-start-start-radius \
            border-style border-top border-top-color border-top-left-radius border-top-right-radius border-top-style \
            border-top-width border-width bottom box-decoration-break box-shadow box-sizing break-after break-before \
            break-inside buffered-rendering caption-side caret-animation caret-color caret-shape clear clip clip-path \
            clip-rule color color-interpolation color-interpolation-filters color-rendering color-scheme column-count \
            column-fill column-gap column-height column-rule column-rule-break column-rule-color column-rule-inset \
            column-rule-inset-cap column-rule-inset-cap-end column-rule-inset-cap-start column-rule-inset-end \
            column-rule-inset-junction column-rule-inset-junction-end column-rule-inset-junction-start \
            column-rule-inset-start column-rule-style column-rule-visibility-items column-rule-width column-span \
            column-width column-wrap columns contain contain-intrinsic-block-size contain-intrinsic-height \
            contain-intrinsic-inline-size contain-intrinsic-size contain-intrinsic-width container container-name \
            container-type content content-visibility continue corner corner-block-end corner-block-end-shape \
            corner-block-start corner-block-start-shape corner-bottom corner-bottom-left corner-bottom-left-shape \
            corner-bottom-right corner-bottom-right-shape corner-bottom-shape corner-end-end corner-end-end-shape \
            corner-end-start corner-end-start-shape corner-inline-end corner-inline-end-shape corner-inline-start \
            corner-inline-start-shape corner-left corner-left-shape corner-right corner-right-shape corner-shape \
            corner-start-end corner-start-end-shape corner-start-start corner-start-start-shape corner-top \
            corner-top-left corner-top-left-shape corner-top-right corner-top-right-shape corner-top-shape \
            counter-increment counter-reset counter-set cursor cx cy d descent-override direction display \
            dominant-baseline dynamic-range-limit empty-cells fallback field-sizing fill fill-opacity fill-rule \
            filter flex flex-basis flex-direction flex-flow flex-grow flex-line-count flex-shrink flex-wrap float \
            flood-color flood-opacity flow-tolerance font font-display font-family font-feature-settings font-kerning \
            font-language-override font-optical-sizing font-palette font-size font-size-adjust font-stretch \
            font-style font-synthesis font-synthesis-small-caps font-synthesis-style font-synthesis-weight \
            font-variant font-variant-alternates font-variant-caps font-variant-east-asian font-variant-emoji \
            font-variant-ligatures font-variant-numeric font-variant-position font-variation-settings font-weight \
            forced-color-adjust frame-sizing gap grid grid-area grid-auto-columns grid-auto-flow grid-auto-rows \
            grid-column grid-column-end grid-column-gap grid-column-start grid-gap grid-lanes grid-lanes-direction \
            grid-lanes-pack grid-row grid-row-end grid-row-gap grid-row-start grid-template grid-template-areas \
            grid-template-columns grid-template-rows hanging-punctuation hash height hostname hyphenate-character \
            hyphenate-limit-chars hyphens image-animation image-orientation image-rendering inherits initial-letter \
            initial-value inline-size inset inset-block inset-block-end inset-block-start inset-inline \
            inset-inline-end inset-inline-start interactivity interest-delay interest-delay-end interest-delay-start \
            interpolate-size isolation justify-content justify-items justify-self left letter-spacing lighting-color \
            line-break line-clamp line-gap-override line-height list-style list-style-image list-style-position \
            list-style-type margin margin-block margin-block-end margin-block-start margin-bottom margin-inline \
            margin-inline-end margin-inline-start margin-left margin-right margin-top margin-trim marker marker-end \
            marker-mid marker-start mask mask-clip mask-composite mask-image mask-mode mask-origin mask-position \
            mask-repeat mask-size mask-type math-depth math-shift math-style max-block-size max-content-sizing \
            max-height max-inline-size max-lines max-width min-block-size min-height min-inline-size min-width \
            mix-blend-mode navigation negative object-fit object-position object-view-box offset offset-anchor \
            offset-distance offset-path offset-position offset-rotate opacity order origin-trial-test-property \
            orphans outline outline-color outline-offset outline-style outline-width overflow overflow-anchor \
            overflow-block overflow-clip-margin overflow-inline overflow-wrap overflow-x overflow-y overlay \
            override-colors overscroll-behavior overscroll-behavior-block overscroll-behavior-inline \
            overscroll-behavior-x overscroll-behavior-y overscroll-container-type pad padding padding-block \
            padding-block-end padding-block-start padding-bottom padding-inline padding-inline-end \
            padding-inline-start padding-left padding-right padding-top page page-break-after page-break-before \
            page-break-inside page-margin-safety page-orientation paint-order path-length pathname pattern \
            perspective perspective-origin place-content place-items place-self pointer-events port position \
            position-anchor position-area position-try position-try-fallbacks position-try-order position-visibility \
            prefix print-color-adjust protocol quotes r range reading-flow reading-order resize result right rotate \
            row-gap row-rule row-rule-break row-rule-color row-rule-inset row-rule-inset-cap row-rule-inset-cap-end \
            row-rule-inset-cap-start row-rule-inset-end row-rule-inset-junction row-rule-inset-junction-end \
            row-rule-inset-junction-start row-rule-inset-start row-rule-style row-rule-visibility-items \
            row-rule-width ruby-align ruby-overhang ruby-position rule rule-break rule-color rule-inset \
            rule-inset-cap rule-inset-end rule-inset-junction rule-inset-start rule-overlap rule-style \
            rule-visibility-items rule-width rx ry scale scroll-axis-lock scroll-behavior scroll-initial-target \
            scroll-margin scroll-margin-block scroll-margin-block-end scroll-margin-block-start scroll-margin-bottom \
            scroll-margin-inline scroll-margin-inline-end scroll-margin-inline-start scroll-margin-left \
            scroll-margin-right scroll-margin-top scroll-marker-group scroll-padding scroll-padding-block \
            scroll-padding-block-end scroll-padding-block-start scroll-padding-bottom scroll-padding-inline \
            scroll-padding-inline-end scroll-padding-inline-start scroll-padding-left scroll-padding-right \
            scroll-padding-top scroll-snap-align scroll-snap-stop scroll-snap-type scroll-target-group \
            scroll-timeline scroll-timeline-axis scroll-timeline-name scrollbar-color scrollbar-gutter \
            scrollbar-width search shape-image-threshold shape-margin shape-outside shape-rendering size size-adjust \
            speak speak-as src stop-color stop-opacity stroke stroke-dasharray stroke-dashoffset stroke-linecap \
            stroke-linejoin stroke-miterlimit stroke-opacity stroke-width suffix symbols syntax system tab-size \
            table-layout text-align text-align-last text-anchor text-autospace text-box text-box-edge text-box-trim \
            text-combine-upright text-decoration text-decoration-color text-decoration-inset text-decoration-line \
            text-decoration-skip-ink text-decoration-skip-spaces text-decoration-style text-decoration-thickness \
            text-emphasis text-emphasis-color text-emphasis-position text-emphasis-style text-fit text-indent \
            text-justify text-orientation text-overflow text-rendering text-shadow text-size-adjust text-spacing \
            text-spacing-trim text-transform text-underline-offset text-underline-position text-wrap text-wrap-mode \
            text-wrap-style timeline-scope timeline-trigger timeline-trigger-activation-range \
            timeline-trigger-activation-range-end timeline-trigger-activation-range-start \
            timeline-trigger-active-range timeline-trigger-active-range-end timeline-trigger-active-range-start \
            timeline-trigger-name timeline-trigger-source top touch-action transform transform-box transform-origin \
            transform-style transition transition-behavior transition-delay transition-duration transition-property \
            transition-timing-function translate trigger-scope types unicode-bidi unicode-range user-select \
            vector-effect vertical-align view-timeline view-timeline-axis view-timeline-inset view-timeline-name \
            view-transition-class view-transition-group view-transition-name view-transition-scope visibility \
            white-space white-space-collapse widows width will-change window-drag word-break word-spacing word-wrap \
            writing-mode x y z-index zoom
            """),
    ]

    static let cssValues: [(kind: String, words: String)] = [
        ("keyword", """
            above absolute activeborder additive activecaption after-white-space ahead alias all all-scroll \
            alphabetic alternate always antialiased appworkspace asterisks attr auto auto-flow avoid avoid-column \
            avoid-page avoid-region axis-pan background backwards baseline below bidi-override blink block block-axis \
            bold bolder border border-box both bottom break break-all break-word bullets button button-bevel \
            buttonface buttonhighlight buttonshadow buttontext calc capitalize caps-lock-indicator caption \
            captiontext caret cell center checkbox circle cjk-decimal clear clip close-quote col-resize collapse \
            color color-burn color-dodge column column-reverse compact condensed contain content contents content-box \
            context-menu continuous copy counter counters cover crop cross crosshair currentcolor cursive cyclic \
            darken dashed decimal decimal-leading-zero default default-button dense destination-atop destination-in \
            destination-out destination-over difference disc discard disclosure-closed disclosure-open document \
            dot-dash dot-dot-dash dotted double down e-resize ease ease-in ease-in-out ease-out element ellipse \
            ellipsis embed end ethiopic-abegede-gez ethiopic-halehame-aa-er ethiopic-halehame-gez ew-resize exclusion \
            expanded extends extra-condensed extra-expanded fantasy fast fill fill-box fixed flat flex flex-end \
            flex-start footnotes forwards from geometricPrecision graytext grid groove hand hard-light help hidden \
            hide higher highlight highlighttext horizontal hsl hsla hue icon ignore inactiveborder inactivecaption \
            inactivecaptiontext infinite infobackground infotext inherit initial inline inline-axis inline-block \
            inline-flex inline-grid inline-table inset inside intrinsic invert italic justify keep-all landscape \
            large larger left level lighter lighten line-through linear linear-gradient lines list-item listbox \
            listitem local logical loud lower lower-hexadecimal lower-latin lower-norwegian lowercase ltr luminosity \
            manipulation match matrix matrix3d medium menu menutext message-box middle min-intrinsic mix monospace \
            move multiple multiple_mask_images multiply n-resize narrower ne-resize nesw-resize no-close-quote \
            no-drop no-open-quote no-repeat none normal not-allowed nowrap ns-resize numbers numeric nw-resize \
            nwse-resize oblique opacity open-quote optimizeLegibility optimizeSpeed outset outside outside-shape \
            overlay overline padding padding-box painted page paused perspective pinch-zoom plus-darker plus-lighter \
            pointer polygon portrait pre pre-line pre-wrap preserve-3d progress push-button radial-gradient radio \
            read-only read-write read-write-plaintext-only rectangle region relative repeat repeating-linear-gradient \
            repeating-radial-gradient repeat-x repeat-y reset reverse rgb rgba ridge right rotate rotate3d rotateX \
            rotateY rotateZ round row row-resize row-reverse rtl run-in running s-resize sans-serif saturation scale \
            scale3d scaleX scaleY scaleZ screen scroll scrollbar scroll-position se-resize self-start self-end \
            semi-condensed semi-expanded separate serif show single skew skewX skewY skip-white-space slide \
            slider-horizontal slider-vertical sliderthumb-horizontal sliderthumb-vertical slow small small-caps \
            small-caption smaller soft-light solid source-atop source-in source-out source-over space space-around \
            space-between space-evenly spell-out square start static status-bar stretch stroke stroke-box sub \
            subpixel-antialiased svg_masks super sw-resize symbolic symbols system-ui table table-caption table-cell \
            table-column table-column-group table-footer-group table-header-group table-row table-row-group text \
            text-bottom text-top textarea textfield thick thin threeddarkshadow threedface threedhighlight \
            threedlightshadow threedshadow to top transform translate translate3d translateX translateY translateZ \
            transparent ultra-condensed ultra-expanded underline unidirectional-pan unset up upper-latin uppercase \
            url var vertical vertical-text view-box visible visibleFill visiblePainted visibleStroke visual w-resize \
            wait wave wider window windowframe windowtext words wrap wrap-reverse x-large x-small xor xx-large \
            xx-small
            """),
        ("constant", """
            aliceblue antiquewhite aqua aquamarine azure beige bisque black blanchedalmond blue blueviolet brown \
            burlywood cadetblue chartreuse chocolate coral cornflowerblue cornsilk crimson cyan darkblue darkcyan \
            darkgoldenrod darkgray darkgreen darkkhaki darkmagenta darkolivegreen darkorange darkorchid darkred \
            darksalmon darkseagreen darkslateblue darkslategray darkturquoise darkviolet deeppink deepskyblue dimgray \
            dodgerblue firebrick floralwhite forestgreen fuchsia gainsboro ghostwhite gold goldenrod gray grey green \
            greenyellow honeydew hotpink indianred indigo ivory khaki lavender lavenderblush lawngreen lemonchiffon \
            lightblue lightcoral lightcyan lightgoldenrodyellow lightgray lightgreen lightpink lightsalmon \
            lightseagreen lightskyblue lightslategray lightsteelblue lightyellow lime limegreen linen magenta maroon \
            mediumaquamarine mediumblue mediumorchid mediumpurple mediumseagreen mediumslateblue mediumspringgreen \
            mediumturquoise mediumvioletred midnightblue mintcream mistyrose moccasin navajowhite navy oldlace olive \
            olivedrab orange orangered orchid palegoldenrod palegreen paleturquoise palevioletred papayawhip \
            peachpuff peru pink plum powderblue purple rebeccapurple red rosybrown royalblue saddlebrown salmon \
            sandybrown seagreen seashell sienna silver skyblue slateblue slategray snow springgreen steelblue tan \
            teal thistle tomato turquoise violet wheat white whitesmoke yellow yellowgreen
            """),
    ]

    static let cssPseudoClasses: [(kind: String, words: String)] = [
        ("class", """
            active after any-link autofill backdrop before checked cue default defined disabled empty enabled \
            file-selector-button first first-child first-letter first-line first-of-type focus focus-visible \
            focus-within fullscreen has host host-context hover in-range indeterminate invalid is lang last-child \
            last-of-type left link marker modal not nth-child nth-last-child nth-last-of-type nth-of-type only-child \
            only-of-type optional out-of-range part placeholder placeholder-shown read-only read-write required right \
            root scope selection slotted target target-text valid visited where
            """),
    ]

    static let cssRules: [(kind: String, words: String)] = [
        ("keyword", """
            @charset @color-profile @container @counter-style @font-face @font-feature-values @font-palette-values \
            @import @keyframes @layer @media @namespace @page @position-try @property @scope @starting-style \
            @supports @view-transition
            """),
    ]

    static let cssTags: [(kind: String, words: String)] = [
        ("type", """
            a abbr address article aside b bdi bdo blockquote body br button canvas caption cite code col colgroup dd \
            del details dfn dialog div dl dt em figcaption figure footer form header hgroup h1 h2 h3 h4 h5 h6 hr html \
            i iframe img input ins kbd label legend li main meter nav ol output p pre ruby section select small \
            source span strong sub summary sup table tbody td template textarea tfoot th thead tr u ul
            """),
    ]

    static let tags = """
        a abbr address area article aside audio b base bdi bdo blockquote body br button canvas caption center cite \
        code col colgroup command data datagrid datalist dd del details dfn div dl dt em embed eventsource fieldset \
        figcaption figure footer form h1 h2 h3 h4 h5 h6 head header hgroup hr html i iframe img input ins kbd keygen \
        label legend li link map mark menu meta meter nav noscript object ol optgroup option output p param pre \
        progress q rp rt ruby samp script section select slot small source span strong style sub summary sup table \
        tbody td template textarea tfoot th thead time title tr track ul var video wbr
        """

    static let commonAttributes = """
        accesskey class contenteditable=true,false contextmenu dir=ltr,rtl,auto draggable=true,false,auto \
        dropzone=copy,move,link,string:,file: hidden=hidden id inert=inert itemid itemprop itemref \
        itemscope=itemscope itemtype lang=ar,bn,de,en-GB,en-US,es,fr,hi,id,ja,pa,pt,ru,tr,zh spellcheck=true,false \
        autocorrect=true,false autocapitalize=true,false style tabindex title translate=yes,no \
        rel=stylesheet,alternate,author,bookmark,help,license,next,nofollow,noreferrer,prefetch,prev,search,tag \
        role=alert,application,article,banner,button,cell,checkbox,complementary,contentinfo,dialog,document,feed,\
        figure,form,grid,gridcell,heading,img,list,listbox,listitem,main,navigation,region,row,rowgroup,search,switch,\
        tab,table,tabpanel,textbox,timer aria-activedescendant aria-atomic=true,false \
        aria-autocomplete=inline,list,both,none aria-busy=true,false aria-checked=true,false,mixed,undefined \
        aria-controls aria-describedby aria-disabled=true,false aria-dropeffect aria-expanded=true,false,undefined \
        aria-flowto aria-grabbed=true,false,undefined aria-haspopup=true,false aria-hidden=true,false \
        aria-invalid=true,false,grammar,spelling aria-label aria-labelledby aria-level aria-live=off,polite,assertive \
        aria-multiline=true,false aria-multiselectable=true,false aria-owns aria-posinset \
        aria-pressed=true,false,mixed,undefined aria-readonly=true,false aria-relevant aria-required=true,false \
        aria-selected=true,false,undefined aria-setsize aria-sort=ascending,descending,none,other aria-valuemax \
        aria-valuemin aria-valuenow aria-valuetext onbeforeunload oncopy oncut ondragstart ondragover ondragleave \
        ondragenter ondragend ondrag onpaste onfocus onblur onchange onclick onload onmousedown onmouseenter \
        onmouseleave onmouseup onkeydown onkeyup onresize onscroll onunload
        """

    static let attributes = """
        a: href ping type media target=_blank,_self,_top,_parent hreflang ; area: alt coords href target ping media \
        hreflang type shape=default,rect,circle,poly ; audio: src mediagroup crossorigin=anonymous,use-credentials \
        preload=none,metadata,auto autoplay=autoplay loop=loop controls=controls ; base: href \
        target=_blank,_self,_top,_parent ; blockquote: cite ; button: form formaction name value autofocus=autofocus \
        disabled=autofocus formenctype=application/x-www-form-urlencoded,multipart/form-data,text/plain \
        formmethod=get,post,put,delete formnovalidate=novalidate formtarget=_blank,_self,_top,_parent \
        type=submit,reset,button ; canvas: width height ; col: span ; colgroup: span ; command: \
        type=command,checkbox,radio label icon radiogroup command title disabled=disabled checked=checked ; data: \
        value ; datagrid: disabled=disabled multiple=multiple ; datalist: data ; del: cite datetime ; details: \
        open=open ; embed: src type width height ; eventsource: src ; fieldset: disabled=disabled form name ; form: \
        action name accept-charset=ascii,utf-8,utf-16,latin1 autocomplete=on,off \
        enctype=application/x-www-form-urlencoded,multipart/form-data,text/plain method=get,post,put,delete \
        novalidate=novalidate target=_blank,_self,_top,_parent ; html: manifest ; iframe: src srcdoc name width \
        height sandbox=allow-top-navigation,allow-same-origin,allow-forms,allow-scripts seamless=seamless ; img: alt \
        src ismap usemap width height crossorigin=anonymous,use-credentials ; input: alt dirname form formaction \
        height list max maxlength min name pattern placeholder size src step value width \
        accept=audio/*,video/*,image/* autocomplete=on,off autofocus=autofocus checked=checked disabled=disabled \
        formenctype=application/x-www-form-urlencoded,multipart/form-data,text/plain formmethod=get,post,put,delete \
        formnovalidate=novalidate formtarget=_blank,_self,_top,_parent multiple=multiple readonly=readonly \
        required=required \
        type=hidden,text,search,tel,url,email,password,datetime,date,month,week,time,datetime-local,number,range,color,\
        checkbox,radio,file,submit,image,reset,button ; ins: cite datetime ; keygen: challenge form name \
        autofocus=autofocus disabled=disabled keytype=RSA ; label: for form ; li: value ; link: href type hreflang \
        media sizes=all,16x16,16x16~32x32,16x16~32x32~64x64 ; map: name ; menu: label type=list,context,toolbar ; \
        meta: content charset=ascii,utf-8,utf-16,latin1 \
        name=viewport,application-name,author,description,generator,keywords \
        http-equiv=content-language,content-type,default-style,refresh ; meter: value min low high max optimum ; \
        object: data type name usemap form width height typemustmatch=typemustmatch ; ol: reversed=reversed start \
        type=1,a,A,i,I ; optgroup: disabled=disabled label ; option: disabled=disabled label selected=selected value \
        ; output: for form name ; param: name value ; progress: value max ; q: cite ; script: type=text/javascript \
        src async=async defer=defer charset=ascii,utf-8,utf-16,latin1 ; select: form name size autofocus=autofocus \
        disabled=disabled multiple=multiple ; slot: name ; source: src type media ; style: type=text/css media scoped \
        ; td: colspan rowspan headers ; textarea: dirname form maxlength name placeholder rows cols \
        autofocus=autofocus disabled=disabled readonly=readonly required=required wrap=soft,hard ; th: colspan \
        rowspan headers scope=row,col,rowgroup,colgroup ; time: datetime ; track: src label default \
        kind=subtitles,captions,descriptions,chapters,metadata srclang ; video: src poster width height \
        crossorigin=anonymous,use-credentials preload=auto,metadata,none autoplay=autoplay mediagroup=movie \
        muted=muted controls=controls ;
        """

    static let children = """
        head: title base link style meta script noscript command ; ol: li script template ul ol ; ul: li script \
        template ul ol ;
        """
}
