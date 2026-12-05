@define foo 42
Start evbk with foo=@foo@
@shell ALLDONE
#!/bin/sh
@for i 1 5
echo i=@i@, foo='@foo@'
@incr foo
@next i
exit 100
ALLDONE
Exit code from \@shell was @__SYSVAL__@, hopefully 100.
End evbk with foo=@foo@
