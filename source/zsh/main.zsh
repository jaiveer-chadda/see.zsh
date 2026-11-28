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
  local -r _NL_hex_code='a'

  # ~~ Multibyte Colours ~~
  local -r _2b_colour=$'\e[1;34m'  # ␛34m
  local -r _3b_colour=$'\e[1;32m'  # ␛32m
  local -r _4b_colour=$'\e[1;31m'  # ␛31m
  local -r _5b_colour=$'\e[1;35m'  # ␛35m
  local -r _6b_colour=$'\e[1;45m'  # ␛45m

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

  opts+=w:   ; local -i 10 u_width=32    # width for column mode ( ≈ `xxd -c` )
  opts+=0:   ; local -i 10 u_zero_pad=2  # how many 0s to add before a hex code
  opts+=N    ; local -i 2  u_show_nl=1   # should NL chars print actual NLs?
  opts+=n    ; local -i 2  u_trail_nl=1  # should there be a trailing newline
  opts+=M    ; local -i 2  u_multibyte=1 # should the input be read as UTF-8?

  local opt OPTARG; local -i 10 OPTIND
  while { getopts "$opts" opt; } {
    case "$opt" {
      #### Input Reading ####
      ( f ) u_files+=( "$OPTARG" );;
      ( M ) u_multibyte=0         ;;

      #### Modes ####
      ( m ) u_mode="$OPTARG"      ;; #y)not fully implemented
      ( t ) u_mode='text'         ;;
      ( l ) u_mode='list'         ;;

      #### Graphics ####
      ( c ) u_do_colours="$OPTARG";;
      ( C ) u_colours="$OPTARG"   ;; #r)not implemented
      ( e ) u_esc_chars="$OPTARG" ;;
      ( E ) u_do_custom="$OPTARG" ;;

      #### Printing ####
      ( n ) u_trail_nl=0          ;;
      ( N ) u_show_nl=0           ;;

      #### Hex Display ####
      ( w ) u_width="$OPTARG"     ;; #y)no effect yet
      ( 0 ) u_zero_pad="$OPTARG"  ;;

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
  local -ra hexes=( "${(@f)hex_str}" )

  # zip `$chars` and `$hexes` together
  local -ra result=( "${(@)chars:^hexes}" )

  # ———————————————————————————————————————————————————————————————————————— #
  # —— Outputting Results —————————————————————————————————————————————————— #

  if (( do_colours )) echo -n "$_hard_reset"  # see ../notes/hard-reset.note

  local -i 2 esc_is_active=0;

  # even though this looks like associative array syntax, it's not.
  #  I'm iterating through the zipped chars and hexes arrays, so zsh splits
  #  them for me, hence the separate char and hex variables
  local char hex colour_name
  for char hex in "${(@)result}"; {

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
      char+="$reset"

    } else {
      # NB: this will only run if `$char` is printable by us
      char="${esc_chars[$char]:-$char}"
      # NB: in non-multibyte mode, $hex is always <= 127, so this'll never run.
      # if the char is non-ascii, colour it based on the number of bits it has
      if (( 16#$hex > 0x7F && do_colours )) {
        # recreate the name of the variable which stores the colour of the char
        #  i.e. `$_4b_colour` for a 4-bit hex code
        colour_name="_${#hex}b_colour"
        char="${(P)colour_name}$char$reset"
      }
    }

    # esc is continued by 0x20 → 0x2F <<< !"#$%&'()*+,-./>>>
    # (not implemented)
    if (( esc_is_active && do_colours )) echo -nE - $'\e[38;5;33m'

    echo -nE - "$char"

    # esc is activated by `0x1B` == <<<\e>>>
    if (( 16#$hex == 0x1B )) esc_is_active=1
    # esc is terminated by `0x40 → 0x7E` == <<<@A–Z[\]^_`a–z{|}~>>>
    # (not fully implemented)
    if (( ( ( ##a <= 16#$hex && 16#$hex <= ##z ) ||
            ( ##A <= 16#$hex && 16#$hex <= ##Z )
          ) && do_colours
    )) {
      echo -nE - $'\e[m'
      esc_is_active=0
    }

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
  if [[ "$u_mode" == 'text' && $u_trail_nl -eq 1 &&
    ( "${(L*)hex/#0#}" != "$_NL_hex_code" || $u_show_nl -eq 0 )
  ]] echo

  if (( do_colours )) echo -n "$_hard_reset"
}

# —————————————————————————————————————————————————————————————————————————— #

# if we're not being sourced, run tests - eqv. to `if __name__ == "__main__"`
if [[ $ZSH_EVAL_CONTEXT == toplevel ]] ${${(%):-%x}:a:h:h}/tests/test.zsh "$@"
