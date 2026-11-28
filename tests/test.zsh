#!/usr/bin/env zsh

source "$SHD/line-functions/source/line.zsh"
source "${${(%):-%x}:a:h:h}/source/zsh/main.zsh"

function see::test () {
  line -d

  # I'm rly confused as to why this is needed
  if [[ $1 == '$'* ]] shift

  echo -n "is this a•normal §tr?"                 | see "$@"; line -d
  echo -n $'this?→\x00, its %s\nlong•"str"-\a␤\\' | see "$@"; line -d
  echo -n $'str　w \x0 a\nnew ± line Δ'            | see "$@"; line -d
  echo -n $'\a\b\e\f\r\n\t\v\x7F\' \\'            | see "$@"; line -d

  echo $'this isn\'t a \u0014 normal•str'         | see "$@"; line -d
  echo $'this?→\x00, is a %%s\nlong•"str"-\a␤\\'  | see "$@"; line -d
  echo $'str w \x0 a\nnew 󰟀 󰘵 󱄖  line'            | see "$@"; line -d
  echo $'\a\b\e \u0019\f\r\n\t\v\'\\'             | see "$@"; line -d
  echo $'     test\e[31m str\e[m'                 | see "$@"; line -d
  echo $'test ----   str\e[m'                    | see "$@"; line -d

  # cat ../resources/control_chars.txt              | see "$@"; line -d
  # cat $0 | head -n 301 | tail -n $(( LINES - 3 )) | see "$@"; line -d
  # cat $0                                          | see "$@"; line -d
}

see::test "$@"
