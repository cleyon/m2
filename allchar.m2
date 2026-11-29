@; allchar.m2
@;
@comment        m2 has built-in char:: names for 0-32 plus 127 (DEL)
@comment        but no others, aside fron char::TAB and char::AT.
@comment        This file provides standard/common/uncommon names for
@comment        various characters, excluding alphabetics and numerals.
@;
@namespace char
@;
@;      <built-in>          0..32
@define EXCL            @{chr  33}
@define      BANG       @{chr  33}
@define      STORE      @{chr  33}
@define QUOT            @{chr  34}
@define NUM             @{chr  35}
@define      SHARP      @{chr  35}
@define DOLLAR          @{chr  36}
@define PERCNT          @{chr  37}
@define AMP             @{chr  38}
@define APOS            @{chr  39}
@define      TICK       @{chr  39}
@define LPAR            @{chr  40}
@define RPAR            @{chr  41}
@define AST             @{chr  42}
@define      STAR       @{chr  42}
@define PLUS            @{chr  43}
@define COMMA           @{chr  44}
@define DASH            @{chr  45}
@define PERIOD          @{chr  46}
@define      DOT        @{chr  46}
@define SOL             @{chr  47}
@define      SLASH      @{chr  47}
@;      0-9                48..57
@define COLON           @{chr  58}
@define SEMI            @{chr  59}
@define LT              @{chr  60}
@define EQUALS          @{chr  61}
@define GT              @{chr  62}
@define QUEST           @{chr  63}
@define      QUERY      @{chr  63}
@define COMMAT          @{chr  64}
@define      FETCH      @{chr  64}
@;      A-Z                65..90
@define LBRACK          @{chr  91}
@define BSOL            @{chr  92}
@define      BACKSL     @{chr  92}
@define RBRACK          @{chr  93}
@define HAT             @{chr  94}
@define      CIRCUMFLEX @{chr  94}
@define UNDERBAR        @{chr  95}
@define      UNDERSCORE @{chr  95}
@define GRAVE           @{chr  96}
@;      a-z               97..122
@define LBRACE          @{chr 123}
@define VERT            @{chr 124}
@define      PIPE       @{chr 124}
@define      VBAR       @{chr 124}
@define RBRACE          @{chr 125}
@define TILDE           @{chr 126}
@;      DEL <built-in>        127
