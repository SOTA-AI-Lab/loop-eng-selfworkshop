# Example: a project already set up for a coding loop

The spec (specs/duration.md) and acceptance tests (tests/acceptance/) are written.
duration.py does not exist yet; the loop builds it. Needs python3 and pytest.

Run the commands below from the workshop root to copy the example into a
disposable repository. For the scripted version, see the
[no-account walkthrough](../../README.md#no-account-walkthrough).

    duration_demo="$(mktemp -d)"
    cp -R coding_loop_kit/example/. "$duration_demo/"
    cd "$duration_demo"
    git init && git add -A && git commit -m "Spec and acceptance tests"
    git tag -f acceptance          # lock the acceptance tests
    ./verify.sh                    # fails: nothing is built yet
    git switch -c loop/duration    # the loop refuses to build on main or master
    ./loop.sh plan                 # writes IMPLEMENTATION_PLAN.md
    git add IMPLEMENTATION_PLAN.md && git commit -m "Approve plan"
    ./loop.sh build 10             # one task per pass, then a review pass

The loop uses the first assistant it finds (claude, codex, then the Cursor CLI).
Choose one with AGENT=codex ./loop.sh ... or in loop.conf.
