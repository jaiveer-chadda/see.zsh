#!/usr/bin/env zsh

# ——————————————————————————————————————————————————————————————————————————— #

function -- () {
  local -r root="${${(%):-%x}:a:h}"
  local file

  for file in "$root/"{error,usage,charsets,read-input}'.zsh'; source "$file"
}

# ——————————————————————————————————————————————————————————————————————————— #

function see () {

  # —— Set Options ————————————————————————————————————————————————————————— #

  setopt local_options warn_create_global multibyte

  # —— Constants ——————————————————————————————————————————————————————————— #

  # ~~ General ~~
  local -r _hard_reset=$'\e[!p\e[m'  # see ../notes/hard-reset.note
  local -ri 16 _ht_hex=0x9 _nl_hex=0xA _esc_hex=0x1B _sqbr_hex=0x5B

  # ~~ Multibyte Colours ~~
  local -r _2b_colour=$'\e[1;34m'  # ␛34m
  local -r _3b_colour=$'\e[1;32m'  # ␛32m
  local -r _4b_colour=$'\e[1;31m'  # ␛31m
  local -r _5b_colour=$'\e[1;35m'  # ␛35m
  local -r _6b_colour=$'\e[1;45m'  # ␛45m

  # ~~ Escape Sequence Colours ~~
  local -r _esc_sequence_col=$'\e[38;5;33;4m'
  local -r _esc_seq_punc_col=$'\e[38;5;33;4m' # $'\e[38;5;33;4;2m'

  # ~~ Tabsize Constants ~~
  local -ri 10 _default_tabsize=4

  local -r _tab_colour=$'\e[38;5;32m'

  local -rA _tab_keylike=( [one]='▶' [arr]='▶' [beg]='─' [mid]='─' [end]='┤' )
  local -rA  _tab_simple=( [one]='→' [arr]='─' [beg]='├' [mid]='─' [end]='┤' )
  local -rA   _tab_arrow=( [one]='▶' [arr]='─' [beg]='─' [mid]='─' [end]='▶' )
  local -rA     _tab_box=( [one]='→' [arr]='▶' [beg]='├' [mid]='─' [end]='┤' )

  # —— Take User Input ————————————————————————————————————————————————————— #

  local opts=':' # this hyphen turns on debug info, which I capture & use below
  opts+=h        # -h : show help / usage info

  # Note: a `u_` prefix indicates a user-inputted value
  opts+=f:   ; local -a u_files          # explicitly pass file(s) as input
  opts+=m:tl ; local u_mode='text'       #y)only kinda implemented

  opts+=c:   ; local u_do_colours='auto' # when to show colours
  opts+=C:   ; local u_colours           # when to show custom characters
  opts+=e:   ; local u_esc_chars         #y)not implemented yet
  opts+=E:   ; local u_do_custom='auto'  # default = unicode - see charsets.zsh
  opts+=i:   ; local u_tabstyle=keylike  # how should tabs be printed?

  opts+=w:   ; local -i 10 u_width=32    # width for column mode ( ≈ `xxd -c` )
  opts+=0:   ; local -i 10 u_zero_pad=2  # how many 0s to add before a hex code
  opts+=T:   ; local -i 10 u_tabsize=0   # how wide to interpret tabs as
  opts+=N    ; local -i 2  u_show_nl=1   # should NL chars print actual NLs?
  opts+=n    ; local -i 2  u_trail_nl=1  # should there be a trailing newline
  opts+=M    ; local -i 2  u_multibyte=1 # should the input be read as UTF-8?

  local opt OPTARG; local -i 10 OPTIND
  while { getopts "$opts" opt; } {
    case "$opt" {
      #### Input Reading ####
      ( f ) u_files+=( "$OPTARG" ) ;;
      ( M ) u_multibyte=0          ;;

      #### Modes ####
      ( m ) u_mode="$OPTARG"       ;; #y)not fully implemented
      ( t ) u_mode='text'          ;;
      ( l ) u_mode='list'          ;;

      #### Graphics ####
      ( c ) u_do_colours="$OPTARG" ;;
      ( C )    u_colours="$OPTARG" ;; #r)not implemented
      ( e )  u_esc_chars="$OPTARG" ;;
      ( E )  u_do_custom="$OPTARG" ;;
      ( i )   u_tabstyle="$OPTARG" ;;

      #### Printing ####
      ( n ) u_trail_nl=0           ;;
      ( N ) u_show_nl=0            ;;
      ( T ) u_tabsize="$OPTARG"    ;;

      #### Hex Display ####
      ( w ) u_width="$OPTARG"      ;; #y)no effect yet
      ( 0 ) u_zero_pad="$OPTARG"   ;;

      #### Usage ####
      ( h ) see::usage       ; return 0 ;;
      ( * ) see::error option; return 1 ;;
    }
  }
  shift 'OPTIND - 1'

  # ———————————————————————————————————————————————————————————————————————— #
  # —— Create Charset —————————————————————————————————————————————————————— #

  local -i 2 do_colours=0
  local -A esc_chars
  local esc_col= reset= unprintable=

  see::make_charset || return $?

  # ———————————————————————————————————————————————————————————————————————— #
  # —— Read Input Files ———————————————————————————————————————————————————— #

  local input
  see::read_input "$@" || return $?

  # ———————————————————————————————————————————————————————————————————————— #
  # —— Preprocessing ——————————————————————————————————————————————————————— #

  # ~— Tabsize Processing —————————————————————— #

  # if we're not showing NLs, then it doesn't make any sense to track tabsize
  if (( ! u_show_nl )) {
    u_tabsize=1
  # default tabsize = 4
  } elif (( u_tabsize == 0 )) {
    u_tabsize=$_default_tabsize
  # if the tabsize needs to be determined
  } elif (( u_tabsize == -1 )) {
    # if `stderr` is connected to a tty
    if [[ -t 2 ]] {
      local yx_pos

      { echo -nE  $'\n\t\e[6n'  # print a tab, then query the caret position
        read -rsd 'R' yx_pos    # read everything until `R`
        echo -nE  $'\r\e[A\e[K' # return to column 0, then clear the line
      } <> /dev/stderr

      # `yx_pos` will be a tab, line number, a semicolon, column number
      # so remove everything until `;` - only the column number should be left
      # then subtract 1, because the caret's already moved 1 position onwards
      #  after printing the original tab
      u_tabsize="$(( ${yx_pos#*;} - 1 ))"

    } else {
      # if we're not connected to a tty, then a value of -1 is invalid
      see::error tabsize
      return 1
    }
  } # else whatever the user set it to

  # ~— Tabstyle Processing ————————————————————— #

  if [[ $u_tabstyle != (keylike|simple|arrow|box) ]] {
    see::error tabstyle
    return 1
  }

  local var tabchr
  for var tabchr in "${(@kv)${(P):-_tab_$u_tabstyle}:?invalid tabstyle}"; {
    local -r "_tab_$var"="$tabchr"
  }

  # ~— Split Input by Character ——————————————— #
  # split `$input` at every !! character !!
  #  - if we're in multibyte mode, then split it at every codepoint
  #  - if we're not, then split it at every byte
  if ! (( u_multibyte )) unsetopt multibyte
  local -ra chars=( "${(@s::)input}" )
  # the `multibyte` option is needed for some other parsing, so re-set it
  setopt multibyte

  # ~— Convert Chars to Hex ———————————————————— #
  # take every char and prepend it with a quote: `\'$^chars`, then use
  #  `printf` to convert each char to hex, adding a NL between hex codes
  local hex_str; printf -v hex_str '%x\n' \'$^chars
  # then split the result by newlines (`f`), and assign it to an array (`@`)
  local -ra hexes=( "${(@f)hex_str%$'\n'}" )

  # zip `$chars` and `$hexes` together
  local -ra result=( "${(@)chars:^hexes}" )

  # ———————————————————————————————————————————————————————————————————————— #
  # —— Outputting Results —————————————————————————————————————————————————— #

  if (( do_colours )) echo -n "$_hard_reset"  # see ../notes/hard-reset.note

  # even though this looks like associative array syntax, it's not.
  #  I'm iterating through the zipped chars and hexes arrays, so zsh splits
  #  them for me, hence the separate char and hex variables
  local char hex colour_name
  local -i 16 hex_num=0
  local -i 10 nxt_tstp=$u_tabsize # number of chars until the next tabstop
  local -i 2  needs_reset=0 esc_is_active=0 last_was_esc=0

  for char hex in "${(@)result}"; {
    hex_num=$(( 16#$hex ))

    # ~— Replace Chars & Print ————————————————— #
    # replace each char with its special representation, if one exists
    # if `$char` can't be printed, then use its hex code instead
    #  - never replace ASCII chars, cos we've defined escapes for all of them
    #  - if we're in multibyte mode (default), then only replace chars if
    #     that aren't printable (mostly spaces, joiners, etc.)
    #  - if we're not in multibyte mode, then replace any non-ASCII character
    # NB: `delete / ^? / \x7F / 0b01111111` is the last ASCII char
    if [[  "$char" != [[:ascii:]]
      && ( "$char" != [[:graph:]] || $u_multibyte -eq 0 )
    ]] {
      char="$unprintable"
      # column mode doesn't need the hex repr, since it'll already have it
      #  so just substitute a star instead
      if [[ "$u_mode" == 'text' ]] { char+="\x$hex:u"; } else { char+='*' }
      needs_reset=1

    } else {
      # NB: this will only run if `$char` is printable by us
      char="${esc_chars[$char]:-$char}"
      # NB: in non-multibyte mode, $hex is always <= 127, so this'll never run.
      # if the char is non-ascii, colour it based on the number of bits it has
      if (( hex_num > 0x7F && do_colours )) {
        # recreate the name of the variable which stores the colour of the char
        #  i.e. `$_4b_colour` for a 4-bit hex code
        colour_name="_${#hex}b_colour"
        char="${(P)colour_name}$char" needs_reset=1
      }
    }

    # ~— Process Escape Sequences —————————————— #

    # if we're not printing colours, then there's no point in trying
    #  to parse escape sequences
    if (( do_colours )) {
      if (( esc_is_active )) {

        # if the escape sequence started on the previous iteration, then ...
        if (( last_was_esc )) {
          # ... check that the character after `\e` is `[`
          #  if it isn't, then the seq is invalid - end parsing
          if (( esc_is_active = ( hex_num == _sqbr_hex ) )) {
            char="$_esc_seq_punc_col$char" needs_reset=1
          }

        } else { # if ! last_was_esc
          # character is a continuation byte (parameter / intermediate byte)
          if (( 0x20 <= hex_num && hex_num <= 0x3F )) {
            # continue parsing as normal
            char="$_esc_sequence_col$char" needs_reset=1

          } else { # if the character isn't a continuation byte ...
            esc_is_active=0  # ... then the esc sequence is over - however,
            # we still need to figure out whether it ended with a
            #  valid or invalid terminating character
            # if valid term - end parsing, but still print the esc seq colour
            if (( 0x40 <= hex_num && hex_num <= 0x7E )) {
              char="$_esc_seq_punc_col$char" needs_reset=1
            }
            # if its not a valid term, then end parsing,
            # and treat the character as a normal char (i.e. no special colour)
          }
        } # fi last_was_esc
      } # fi esc_is_active

      # if we find `\e`, then mark it as the last char, and start parsing
      #  this needs to happen after everything else, so that the `last_was_esc`
      #  is seen by the next iteration, rather than this one
      (( ( last_was_esc = ( hex_num == _esc_hex ) ) && ( esc_is_active = 1 ) ))
    } # fi do_colours

    # —— Calculate Tab Char ———————————————————— #

    if (( u_tabsize >= 2 )) {
      if (( hex_num == _ht_hex )) {
        char=  # reset the char string, and add the colour if needed
        if (( do_colours )) char+="$_tab_colour"

        # if there's only 1 place left until the next tabstop,
        #  print the char specified for this edge case
        if (( nxt_tstp == 1 )) {
          char+="$_tab_one"

        } else { # if there's more than 1 place to the next tabstop
          # firstly, add the beginning char `├`
          # then add as many `─`s as needed, to reach the char before the stop
          #  if there's enough space, add an arrow to indicate that it's a tab
          # then add the ending char `┤`
          char+="$_tab_beg${(pl:nxt_tstp - 2::$_tab_mid::$_tab_arr:)}$_tab_end"
        }
        # reset the tabstop, and mark the character sequence for resetting
        (( nxt_tstp = u_tabsize, needs_reset = 1 ))

      } else {
        # - if this char is a newline, reset `nxt_tstp` to 0 (`u_tabsize`)
        # - otherwise, decrement `nxt_tstp`, then calculate the
        #   number of characters to the next tabstop
        # - if that number was `0`, then reset `nxt_tstp` to `u_tabsize`
        ((  ( hex_num == _nl_hex )
          ? ( nxt_tstp = ( u_tabsize ) )
          : ( nxt_tstp = ( u_tabsize + nxt_tstp - 1 ) % u_tabsize ) ||
            ( nxt_tstp = ( u_tabsize ) )
        ))
      }
    }

    # ~— Print Char ———————————————————————————— #

    echo -nE - "$char"

    if (( do_colours && needs_reset )) echo -nE - "$reset"

    # ~— Text Mode ————————————————————————————— #
    # there's no more processing to do for text mode
    if [[ "$u_mode" == 'text' ]] continue

    # ~— List Mode ————————————————————————————— #
    # add a left padding to the hex chars which need it
    if (( $#hex < u_zero_pad )) hex="${(l:u_zero_pad::0:)hex}"

    # print the hex code, separator, and a newline
    #  also, make the hex code uppercase, and left-pad it with 5 spaces
    echo "  :  ${(Ul. u_multibyte ? 5 : 2 .)hex}"
  }

  # —— Final Cleanup ——————————————————————————— #
  # print a final newline if we're in text mode, and if the last char of the
  #  text wasn't already a newline.
  # (this is since we're using `echo -n`, which doesn't do trailing newlines)
  if [[ "$u_mode" == 'text' ]] && (( u_trail_nl &&
    ! ( hex_num == _nl_hex && u_show_nl )
  )) echo

  if (( do_colours )) echo -n "$_hard_reset"
}

# —————————————————————————————————————————————————————————————————————————— #

# if we're not being sourced, run tests - eqv. to `if __name__ == "__main__"`
if [[ $ZSH_EVAL_CONTEXT == toplevel ]] ${${(%):-%x}:a:h:h}/tests/test.zsh "$@"

# —————————————————————————————————————————————————————————————————————————— #

# spell:ignore sqbr tstp
