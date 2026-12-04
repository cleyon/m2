.PHONY:	all man manview callgraph callgraph-full clean distclean lint tags \
	bat funcs vars \
	debug check test shellcheck \
	check-quiet   test-quiet   quiet-check   quiet-test \
	check-verbose test-verbose verbose-check verbose-test \
	testlog testlog-verbose testlog-quiet

IGNORE=.callgraph_grex
GOOD_M2=/Users/cleyon/bin-n.yuuko/m2
AWK=/usr/bin/awk
GAWK=/usr/local/bin/gawk
MAWK=/usr/local/bin/mawk
NAWK=/usr/bin/nawk
MY_CALLGRAPH=~/repos.cp/github.com/koknat/callGraph/callGraph
TAGS=ctags -e

CALLGRAPH=$(MY_CALLGRAPH) m2 -language awk

all:
	@sh -c 'echo "Say what now?"; exit 1'

man: m2.cat1

manview: m2.cat1
	less m2.cat1

$(IGNORE): callgraph.ignore
	grex -g --file $^ | sed 's/^.\(.*\).$$/\1/' > $@

m2.png: m2 $(IGNORE)
	$(CALLGRAPH) -output $@ -noShow -ignore "`cat $(IGNORE)`"

callgraph: m2.png
	open $^

callgraph-full:
	$(CALLGRAPH) -output m2-full.png

m2-callgraph.yml: m2 $(IGNORE)
	$(CALLGRAPH) -ymlOut $@ -noShow -ignore "`cat $(IGNORE)`"

m2-callgraph.json: m2 $(IGNORE)
	$(CALLGRAPH) -jsnOut $@ -noShow -ignore "`cat $(IGNORE)`"

debug:
	$(GAWK) -D -f m2

m2.cat1: m2.1
	tbl $^ | nroff -mdoc > $@

m2.ps: m2.1
	tbl $^ | groff -Tps -mdoc > $@

m2.pdf: m2.ps
	pstopdf $^ -o $@

gm2: m2
	sed '1s,$(AWK),$(GAWK),' $^ > $@
	chmod +x $@

mm2: m2
	sed '1s,$(AWK),$(MAWK),' $^ > $@
	chmod +x $@

nm2: m2
	sed '1s,$(AWK),$(NAWK),' $^ > $@
	chmod +x $@

awkfuncs.out: m2
	@rm -f $@
	grep '^function' $^ | sed 's/(.*//' | awk '{print $$2}' | sort > $@

funcs: awkfuncs.out

awkvars.out: m2
	@rm -f $@
	$(GAWK) -d -f $^ /dev/null >/dev/null

vars: awkvars.out

bat:
	bat -S  --language awk --theme ansi m2

clean:
	rm -f  m2.cat1  m2.dot  test.log.*  tests/*/*/*.actual_*  tests/*/*/*.expected_*

distclean: clean
	rm -f *~ awkvars.out awkfuncs.out

lint:
	@$(GAWK) --source 'BEGIN{exit} END{exit}' -f m2 --lint --posix /dev/null

tags:
	$(TAGS) m2

check-verbose test-verbose verbose-check verbose-test:
	@date
	@/usr/bin/time nice ./check.sh
	@date

check test check-quiet test-quiet quiet-check quiet-test:
	@/usr/bin/time nice ./check.sh </dev/null 2>&1 | grep -v 'PASSED \*\*\*$$'
	@date

testlog-verbose:
	@date
	@timeout 90 /usr/bin/time nice ./check.sh </dev/null >test.log.`ts` 2>&1
	@date

testlog testlog-quiet:
	@timeout 90 /usr/bin/time nice ./check.sh </dev/null | grep -v 'PASSED \*\*\*$$' >test.log.`ts` 2>&1
	@date

shellcheck:
	shellcheck -e SC2003,SC3043 --color=always check.sh
