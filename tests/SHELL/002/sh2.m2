@define FOO 1
@shell ALLDONE
@for X 1 3
echo FOO=@FOO@
@next X
ALLDONE
