#!/bin/sh

# check.sh - run m2 test suite
#
# DESCRIPTION
# ===========
# Run the *.m2 scripts in the "tests" subdirectory.  For each test,
# compare m2 output against the contents of TESTNAME.out, which contains
# the expected output.  Error messages and exit codes are also checked.
#
# USAGE
# =====
#       $ check.sh                              # Run all tests in "tests" subdirectory
#       $ check.sh CATEGORY                     # Run all tests in all series in CATEGORY
#       $ check.sh CATEGORY/SERIES              # Run all tests in SERIES
#       $ check.sh CATEGORY/SERIES/TESTNAME     # Run one specific test, file TESTNAME.m2
#
# CATEGORY/SERIES/TESTNAME
# ========================
# Tests are separated into broad CATEGORIES which cover all major system
# commands and functions, such as: file include/paste, comment handling,
# diversions, subshell handling, defining new new commands, etc.
# Categories are short names in all caps.
#
# Each category is divided into a SERIES of tests, identified by a
# three-digit number, starting at either 000 or 001 depending on the
# test writer's temperament and/or phase of moon.  The tests in a series
# should relate to a similar theme exercise one specific functional
# component.  For example, one series might include a few checks for
# when a command when supplied with too few, correct number, or too many
# arguments.  Another series might test undefined or anomalous behavior.
#
# TESTNAME is the base file name for the test, which has an .m2 extension.
#
# EXIT CODE
# =========
# It is expected that m2 will succeed and exit with a zero status.  If
# that is not the case (i.e., you expect the test to fail and exit with
# a non-zero status), the expected code must be put in TESTNAME.exit.
# If you expect error messages to be be printed, they must go into
# TESTNAME.err (NB - *not* TESTNAME.out!)  The test will fail if errors
# occur and these files are missing or empty.
#
# FILE NAMING CONVENTION
# ======================
# User-specified config files:
# ----------------------------
# TESTNAME.disabled         If present, TESTNAME is not executed for testing.
# TESTNAME.err              If present, expected m2 error text.  Default "".
# TESTNAME.exit             If present, expected m2 exit code.  Default 0.
# TESTNAME.m2               m2 input file.
# TESTNAME.note             If present, will be shown if test fails.
# TESTNAME.out              Expected m2 standard output.  Required to exist even if empty.
#                           This catches random .m2 files being interpreted as tests, and
#                           also requires a test to positively specify "no output expected".
# TESTNAME.sh               If present, this script will be invoked with sh to run the test.
# TESTNAME.showdiff         If present, show diff of expected/actual output on failure.
#
# Temporary working files, deleted after test run:
# ------------------------------------------------
# TESTNAME.actual_err       m2 run standard error
# TESTNAME.actual_exit      m2 run exit code
# TESTNAME.actual_out       m2 run standard output
# TESTNAME.expected_err     Copy of desired error text, if any, default blank
# TESTNAME.expected_exit    Copy of desired exit code
# TESTNAME.expected_out     Copy of desired output text, if any, default blank
#
# TEST OUTPUT
# ===========
# Framework control messages begin with "!!!", followed by a KEYWORD and info.
# Complete list of control messages:
#       !!! ABEND: <error message>
#       !!! ELAPSED TIME: <N> s
#       !!! JOB BEGIN: <date>
#       !!! JOB END: <date>
#       !!! RESULTS SUMMARY:  <N> tests
#       !!! TEST RUN STATUS: { SUCCESS, FAILURE, INTERRUPTED, DISASTER }
#       !!! TEST RUN: START
#       !!! TEST RUN: STOP
#
# Test ids and results are shown on lines beginning and ending with "***":
#       *** TEST 42: NEWCMD/004/simple.m2 ... PASSED ***
# Exit status codes and data streams are shown in sections whose titles appear
#        >> Like This
#
# EXIT STATUS
# ===========
# 0     all tests passed
# 1     interrupted by signal
# 127   at least one test failed
#
# ORIGINAL CODE & AUTHOR
# ======================
# check script for GNU ed - The GNU line editor
# Copyright (C) 2006-2023 Antonio Diaz Diaz.
# This script is free software; you have unlimited permission
# to copy, distribute, and modify it.
#
# USER CONFIGURABLE SETTINGS
# ==========================
# These two variables are user-settable:
debug="false"		# set to "true" for extra messages
diff_opt="-u"           # options for diff(1)
busybox_awk="false"	# set to "true" to invoke m2 as "busybox awk -f ..."
gawk_trad="false"       # set to "true" to invoke m2 as "gawk --traditional"
mawk_trad="false"       # set to "true" to invoke m2 as "mawk -W traditional"

#
##      Noli me tangere
#
LC_ALL=C
export LC_ALL
rc=0
ntest=0
npass=0
nskip=0
nfail=0


framework_error()
{
    if [ $# -eq 0 ]; then
        echo "!!! ABEND: Failure in testing framework"
    else
        echo "!!! ABEND: $*"
    fi
    exit 1
}


cat_or_nodata()
{
    local file
    file="$1"
    [ ! -f "$file" ] && framework_error "File '$file' does not exist"
    [ -s "$file" ] && < "$file" sed 's/^/\t/' || printf "\t<NO_DATA>\n"
}


lines()
{
    local nline
    local plural
    nline="$(wc -l "$@" 2>/dev/null | awk '{ print $1 }')"
    if [ -z "$nline" ]; then
        echo "lines: Problem with '" "$@" "'"  1>&2
        nline="0"
    fi
    [ "$nline" -ne 1 ] && plural="s" || plural=""
    echo "${nline} line${plural}"
}


describe_exit_code()
{
    local desc
    case $1 in
        0)  desc="OK" ;;
        1)  desc="M2 ERROR" ;;    # internal error()
        2)  desc="USER ERROR" ;;  # @error TEXT
        65) desc="MATH ERROR" ;;  # @expr MATH@
        66) desc="NO INPUT" ;;    # no files
        70) desc="PANIC" ;;
        77) desc="SECURITY VIOLATION" ;;
        *)  desc="UNKNOWN" ;;     # should not happen
    esac
    printf "%d (%s)" $1 $desc
}


summarize_tests()
{
    local pass_pct;     pass_pct=0.0
    local skip_pct;     skip_pct=0.0
    local fail_pct;     fail_pct=0.0
    local intr_pct;     intr_pct=0.0
    local intr;         intr="false"
    local np;           np=${npass:=0}
    local ns;           ns=${nskip:=0}
    local nf;           nf=${nfail:=0}
    local nt;           nt=${ntest:=0}
    local chk;          chk=$(expr "$np" + "$ns" + "$nf" - "$nt")

    if [ "$chk" -eq -1 ]; then
        intr="true"
    elif [ "$chk" -ne 0 ]; then
        framework_error "Bad counting: npass+nskip+nfail-ntest = ${chk} != 0"
    fi

    if [ "$ntest" -ne 0 ]; then
        pass_pct=$(echo "scale=5; $npass*100/$ntest" | bc)
        skip_pct=$(echo "scale=5; $nskip*100/$ntest" | bc)
        fail_pct=$(echo "scale=5; $nfail*100/$ntest" | bc)
        if [ "$intr" = "true" ]; then
            intr_pct=$(echo "scale=5; 1*100/$ntest" | bc)
        fi
    fi

    local plural
    [ "$ntest" -ne 1 ] && plural="s" || plural=""
    printf "!!! RESULTS SUMMARY: %d test%s:\n" "$ntest" "$plural"
    [ "$npass" -gt 0 ]   && printf "!!!     %3d passed (%.2f%%)\n"  "$npass" "$pass_pct"
    [ "$nfail" -gt 0 ]   && printf "!!!     %3d failed (%.2f%%)\n"  "$nfail" "$fail_pct"
    [ "$nskip" -gt 0 ]   && printf "!!!     %3d skipped (%.2f%%)\n" "$nskip" "$skip_pct"
    [ "$intr" = "true" ] && printf "!!!     %3d interrupted (%.2f%%)\n"   1  "$intr_pct"
}


# Check if we can run M2.  The *actual* test invocation is performed in
# function run_test() below.
objdir=$(pwd)
[ "$debug" = "true" ] && echo "objdir  is $objdir"
new_M2="${objdir}"/m2
if [ "$busybox_awk" = "true" ]; then
    busybox awk -f "$new_M2" /dev/null >/dev/null 2>&1 \
       || framework_error "Error executing \"busybox awk -f $new_M2\""
elif [ "$gawk_trad" = "true" ]; then
    gawk --traditional -f "$new_M2" /dev/null >/dev/null 2>&1 \
       || framework_error "Error executing \"gawk --traditional -f $new_M2\""
elif [ "$mawk_trad" = "true" ]; then
    mawk -W traditional -f "$new_M2" /dev/null >/dev/null 2>&1 \
       || framework_error "Error executing \"mawk -W traditional -f $new_M2\""
else
    # [ -f "${new_M2}" -a -x "${new_M2}" ] || framework_error "Error executing \"${new_M2}\""
    if [ ! -f "${new_M2}" ] || [ ! -x "${new_M2}" ]; then
        framework_error "Error executing \"${new_M2}\""
    fi
fi

testdir="$(pwd)/tests"
[ -d "$testdir" ] || framework_error "$testdir is not a directory"
[ "$debug" = "true" ] && echo "testdir is $testdir"


test_all_categories()
{
    cd "$testdir" || framework_error "Could not chdir to $testdir"
    for CATEGORY in [A-Z]*; do
        test_category "${CATEGORY}"
    done
    cd ..
}


test_category()
{
    local CATEGORY
    CATEGORY="$1"
    [ -d "$CATEGORY" ] || framework_error "$CATEGORY is not a category"
    cd "$CATEGORY" || framework_error "Could not chdir to $CATEGORY"
    for SERIES in ???; do
        [ "$SERIES" = "???" ] && continue # if no numbered subdirectories
        test_series "${CATEGORY}" "${SERIES}"
    done
    cd ..
}


test_series()
{
    local CATEGORY
    local SERIES
    local test_id
    CATEGORY="$1"
    SERIES="$2"

    [ -d "$SERIES" ] || framework_error "$CATEGORY/$SERIES is not a series"
    cd "$SERIES" || framework_error "Could not chdir to $SERIES"
    test_id=$(echo "$CATEGORY/$SERIES" | sed "s,${testdir}/,,")
    if [ -f test.disabled ]; then
        echo "*** SKIPPED: $test_id - Series disabled ***"
        cd ..
        return
    fi
    for M2_FILE in *.m2 ; do
        [ "$debug" = "true" ] && echo "cwd is $(pwd)"
        [ "$debug" = "true" ] && echo "path is \"$CATEGORY/$SERIES/$M2_FILE\""
        run_test "${CATEGORY}" "${SERIES}" "${M2_FILE}"
    done
    cd ..
}


run_test()
{
    local CATEGORY
    local SERIES
    local M2_FILE
    local test_id
    local saw_errors
    local TESTNAME
    local testfile
    local hanging
    local elapsed
    local noted
    local chk_exit_code
    local chk_error_text
    local chk_output_text
    local linz

    CATEGORY="$1"
    SERIES="$2"
    M2_FILE="$3"
    test_id=$(echo "$CATEGORY/$SERIES" | sed "s,${testdir}/,,")
    saw_errors=0
    hanging=0
    noted=0

    if [ ! -f "$M2_FILE" ]; then
        M2_FILE="${M2_FILE}.m2"
        if [ ! -f "$M2_FILE" ]; then
            printf "*** TEST #%3d  %s ... SKIPPED: No test files ***\n" \
                   "$ntest" "$test_id"
            return
        fi
    fi

    ntest=$(expr "$ntest" + 1)
    TESTNAME=$(echo "$M2_FILE" | sed 's,^.*/,,;s,\.m2$,,')   # remove CATEGORY and ext
    [ "$debug" = "true" ] && echo "TESTNAME is $TESTNAME"
    testfile="${test_id}/${TESTNAME}.m2"
    printf "*** TEST #%3d  %s ... " \
           "$ntest" "$testfile"
    hanging=1

    if [ ! -s "$M2_FILE" ]; then
        echo "SKIPPED: Empty test file ***"
        nskip=$(expr "$nskip" + 1)
        return
    fi
    if [ -f "${TESTNAME}.disabled" ]; then
        echo "SKIPPED: Test disabled ***"
        nskip=$(expr "$nskip" + 1)
        return
    fi

    rm -f "${TESTNAME}".expected_* "${TESTNAME}".actual_*
    trap '[ $hanging -eq 1 ] && echo; echo; echo "!!! TEST RUN: STOP"; echo "!!! TEST RUN STATUS: INTERRUPTED - Test run incomplete"; rm -f ${TESTNAME}.expected_* ${TESTNAME}.actual_*; summarize_tests; echo "!!! JOB END: $(date)"; time_end="$(date +%s)"; elapsed=$(echo "${time_end}-${time_begin}" | bc); echo "!!! ELAPSED TIME: $elapsed s"; exit 1' 1 2 3 15

    if [ ! -r "$M2_FILE" ]; then
        nfail=$(expr "$nfail" + 1)
        printf "FAILED %d: Unreadable test file ***\n"   "$nfail"
        rc=127
        return
    fi
    if [ ! -f "${TESTNAME}.out" ]; then
        nfail=$(expr "$nfail" + 1)
        printf "FAILED %d: %s.out does not exist ***\n" \
               "$nfail" "$TESTNAME"
        rc=127
        return
    fi

    #
    ##  Stash any expected error output and exit code
    #
    cp "${TESTNAME}.out" "${TESTNAME}.expected_out"
    if [ -f "${TESTNAME}.exit" ]; then
        cp "${TESTNAME}.exit" "${TESTNAME}.expected_exit"
    else
        echo "0" >"${TESTNAME}.expected_exit"
    fi
    if [ -f "${TESTNAME}.err" ]; then
        cp "${TESTNAME}.err" "${TESTNAME}.expected_err"
    else
        cp /dev/null "${TESTNAME}.expected_err"
    fi

    #
    ##  Run the test here
    #
    if [ -r "${TESTNAME}.sh" ]; then
        # Since we set up stdout and stderr here,
        # don't try to change them in TESTNAME.sh
        /bin/sh "${TESTNAME}.sh" "$new_M2" "$M2_FILE" > "${TESTNAME}.actual_out" 2> "${TESTNAME}.actual_err"
    elif [ "$busybox_awk" = "true" ]; then
        busybox awk -f "$new_M2" init=0 "$M2_FILE" > "${TESTNAME}.actual_out" 2> "${TESTNAME}.actual_err"
    elif [ "$gawk_trad" = "true" ]; then
        gawk --traditional -f "$new_M2" init=0 "$M2_FILE" > "${TESTNAME}.actual_out" 2> "${TESTNAME}.actual_err"
    elif [ "$mawk_trad" = "true" ]; then
        mawk -W traditional -f "$new_M2" init=0 "$M2_FILE" > "${TESTNAME}.actual_out" 2> "${TESTNAME}.actual_err"
    else
        "$new_M2" init=0 "$M2_FILE" > "${TESTNAME}.actual_out" 2> "${TESTNAME}.actual_err"
    fi
    echo $? > "${TESTNAME}.actual_exit"

    #
    ##  Three things are checked:
    ##  1. Exit code
    ##  2. Error text
    ##  3. Output text
    #
    cmp -s "${TESTNAME}.actual_exit" "${TESTNAME}.expected_exit"
      chk_exit_code=$?
    cmp -s "${TESTNAME}.actual_err"  "${TESTNAME}.expected_err"
      chk_error_text=$?
    cmp -s "${TESTNAME}.actual_out"  "${TESTNAME}.expected_out"
      chk_output_text=$?

    # if [ "$chk_exit_code" -eq 0 -a "$chk_error_text" -eq 0 -a "$chk_output_text" -eq 0 ]; then
    if [ "$chk_exit_code" -eq 0 ] && [ "$chk_error_text" -eq 0 ] && [ "$chk_output_text" -eq 0 ]; then
        # Test passed
        echo "PASSED ***"
        npass=$(expr "$npass" + 1)
        rm -f "${TESTNAME}".actual_* "${TESTNAME}".expected_*
        return
    fi

    # Test has failed, so dig into why
    nfail=$(expr "$nfail" + 1)
    if [ "$hanging" -eq 1 ]; then
        printf "FAILED %d ***\n"  "$nfail"
        hanging=0
    fi
    rc=127
    [ "$noted" -eq 0 ] && [ -r "${TESTNAME}.note" ] &&
        echo " >> Note - $(cat "${TESTNAME}".note)"; noted=1

    #
    ##  Check exit code
    #
    if [ "$chk_exit_code" -eq 0 ]; then
        printf " >> Pass - Exit Code\n"
    else
        printf " >> Fail - Exit Code (%s)\n" "$testfile"
        printf "    - Expected %s but got %s\n" \
               "$(describe_exit_code $(cat ${TESTNAME}.expected_exit))" \
               "$(describe_exit_code $(cat ${TESTNAME}.actual_exit))"
    fi

    #
    ##  Check error messages
    #
    if [ "$chk_error_text" -eq 0 ]; then
        printf " >> Pass - Error Text\n"
    else
        printf " >> Fail - Error Text (%s)\n" "$testfile"

        if [ -f "${TESTNAME}.showdiff" ]; then
            echo " >> Diff - Expected Errors vs Actual Errors:"
            diff "${diff_opt}" "${TESTNAME}.expected_err" "${TESTNAME}.actual_err" | sed 's/^/\t/'
        else
            linz=$(lines "${TESTNAME}.expected_err")
            echo "    - Expected Errors ($linz):"
            cat_or_nodata "${TESTNAME}.expected_err"
            linz=$(lines "${TESTNAME}.actual_err")
            echo "    - Actual Errors ($linz):"
            cat_or_nodata "${TESTNAME}.actual_err"
        fi
        saw_errors=1
    fi

    #
    ##  Check actual output
    #
    if [ "$chk_output_text" -eq 0 ]; then
        printf " >> Pass - Output Text\n"
    else
        printf " >> Fail - Output Text (%s)\n" "$testfile"

        if [ -f "${TESTNAME}.showdiff" ]; then
            echo " >> Diff - Expected Output vs Actual Output:"
            diff "${diff_opt}" "${TESTNAME}.expected_out" "${TESTNAME}.actual_out" | sed 's/^/\t/'
        else
            linz=$(lines "${TESTNAME}.expected_out")
            echo "    - Expected Output ($linz):"
            cat_or_nodata "${TESTNAME}.expected_out"
            linz=$(lines "${TESTNAME}.actual_out")
            echo "    - Actual Output ($linz):"
            cat_or_nodata "${TESTNAME}.actual_out"
        fi
        if [ "$saw_errors" -eq 0 ] && [ -s "${TESTNAME}.actual_err" ]; then
            linz=$(lines "${TESTNAME}.actual_err")
            echo "    - Actual/Expected Errors ($linz):"
            cat_or_nodata "${TESTNAME}.actual_err"
        fi
    fi

    rm -f "${TESTNAME}".expected_*
    # Retain ${TESTNAME}.actual_* for further investigation
}

test_something()
{
    local slashes
    local category
    local series
    local file

    # Consolidate, remove trailing, then count slashes
    testwhat=$(echo "$1" | tr -s /)
    testwhat=${testwhat%/}
    slashes=$(echo "$testwhat" | tr -dc / | wc -c | tr -dc '0-9')
    [ "$debug" = "true" ] && echo "slashes=$slashes"


    case $slashes in
        0) category=$testwhat
           cd "$testdir" || framework_error "Could not chdir to $testdir"
           test_category "$category"
           cd ..
           ;;
        1) category=$(echo "$testwhat" | awk -F/ '{ print $1 }')
           series=$(echo "$testwhat" | awk -F/ '{ print $2 }')
           [ -d "$testdir/$category" ] || framework_error "$category is not a category"
           cd "$testdir/$category" || framework_error "Could not chdir to $testdir/$category"
           test_series "$category" "$series"
           cd ../..
           ;;
        2) category=$(echo "$testwhat" | awk -F/ '{ print $1 }')
           series=$(echo "$testwhat" | awk -F/ '{ print $2 }')
           [ -d "$testdir/$category/$series" ] || framework_error "$category/$series is not a series"
           cd "$testdir/$category/$series" || framework_error "Could not chdir to $testdir/$category/$series"
           file=$(echo "$testwhat" | awk -F/ '{ print $3 }')
           run_test "$category" "$series" "$file"
           cd ../../..
           ;;
        *) framework_error "Invocation error: Bad # slashes" ;;
    esac
}


if [ "$debug" = "true" ]; then
    echo "cwd     is $(pwd)"
    echo "I see $# arguments"
fi
echo "!!! JOB BEGIN: $(date)"
time_begin=$(date +%s)

echo "!!! TEST RUN: START"
if [ $# -eq 0 ]; then
    test_all_categories
else
    while [ $# -gt 0 ]; do
        test_something "$1"
        shift
    done
fi
echo "!!! TEST RUN: STOP"

if [ "${rc}" -eq 0 ] ; then
    echo "!!! TEST RUN STATUS: SUCCESS - All tests completed successfully"
    [ "$(expr "$npass" + "$nskip")" -ne "$ntest" ] &&
        framework_error "Bad counting: npass ${npass} = nskip ${nskip} != ntest ${ntest}"
elif [ "$nfail" -eq "$ntest" ]; then
    echo "!!! TEST RUN STATUS: DISASTER - All tests failed"
else
    [ "$nfail" -ne 1 ] && plural="s" || plural=""
    fail_pct=$(echo "scale=0; $nfail*100/$ntest" | bc)
    #echo $fail_pct
    if   [ "$nfail" -eq 1 ];     then descr="One"
    elif [ "$nfail" -lt 10 ];    then descr="Only a few"
    elif [ "$fail_pct" -lt  6 ]; then descr="A small number of"
    elif [ "$fail_pct" -lt 16 ]; then descr="Some"
    elif [ "$fail_pct" -lt 26 ]; then descr="Several"
    elif [ "$fail_pct" -lt 36 ]; then descr="A number of"
    elif [ "$fail_pct" -lt 46 ]; then descr="Multiple"
    elif [ "$fail_pct" -lt 56 ]; then descr="Many"
    elif [ "$fail_pct" -lt 66 ]; then descr="Numerous"
    elif [ "$fail_pct" -lt 76 ]; then descr="A large number of"
    elif [ "$fail_pct" -lt 86 ]; then descr="Myriad"
    elif [ "$fail_pct" -lt 96 ]; then descr="Most"
    elif [ "$npass" -lt 10 ];    then descr="Virtually every"; plural=""
    else                              descr="Nearly all"; fi

    echo "!!! TEST RUN STATUS: FAILURE - ${descr} test${plural} failed"
fi

summarize_tests
echo "!!! JOB END: $(date)"
time_end=$(date +%s)
elapsed=$(echo "${time_end}-${time_begin}" | bc)
echo "!!! ELAPSED TIME: $elapsed s"
exit "${rc}"
