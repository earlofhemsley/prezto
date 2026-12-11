# deploy few into various environments
# only works in the axon-ui git repo
# this could be improved to change directory into that repo first, but meh. not a big deal
# this could also be improved by not allowing a deployment into staging and prod unless the branch is master

validate_input() {
    ENV=ag1
    if [ "$1" != "" ]; then
        if [[ "$1" != "ag1" && "$1" != "staging" && "$1" != "prod" ]]; then
            echo "invalid environment. valid environments are ag1, staging, and prod"
            return 1
        fi
        ENV="$1"
    fi

    if [ "${2}" != "" ]; then
      if [[ "${2}" != "few" && "${2}" != "net-test" && ${2} != "internal-admin-portal" ]]; then
        echo "invalid application. valid apps are few, net-test, and internal-admin-portal"
        return 1
      fi
      APP="${2}"
    fi

    return 0
}



ui_deploy() {
  validate_input $1 $2
  RESULT=$?
  if [ $((RESULT)) -eq 0 ]; then
    gh workflow run ais-${ENV}-pipeline.yaml -r $(git branch --show-current) -F packages=vr-"${APP}"
    sleep 3
    xdg-open $(gh run list --workflow=ais-${ENV}-pipeline.yaml -e workflow_dispatch -u lhemsley --json status,url -q '[.[] | select(.status != "completed")] | .[0].url')
  else
    echo "sorry charlie. invalid usage. Usage: ui_deploy (ag1|staging|prod) (few|net-test|internal-admin-portal)"
  fi
}

view_deploy() {
  validate_input $1
  RESULT=$?
  if [ $((RESULT)) -eq 0 ]; then
    xdg-open $(gh run list --workflow=ais-${ENV}-pipeline.yaml -e workflow_dispatch -u lhemsley --json status,url -q '[.[] | select(.status != "completed")] | .[0].url')
  fi
}

alias prv="gh pr view --web"

npr() {
  local title=""
  local reviewers=()
  local args=()

  while [[ $# -gt 0 ]]; do
    case $1 in
      -t)
        title=$2
        shift 2
        ;;
      -a)
        reviewers+=("dloman" "dwild" "abirutis")
        shift
        ;;
      -v)
        reviewers+=("vr/vrpod4")
        shift
        ;;
      -l)
        reviewers+=("dloman")
        shift
        ;;
      -w)
        reviewers+=("dwild")
        shift
        ;;
      -b)
        reviewers+=("abirutis")
        shift
        ;;
      *)
        args+=("$1")
        shift
        ;;
    esac
  done



  # Ensure a title was provided.
  if [[ -z "$title" ]]; then
    echo "Error: No title provided. Use -t \"<title>\" to set the PR title."
    return 1
  fi

  local reviewers_arg=""
  if [[ "${#reviewers[@]}" -gt 0 ]]; then
    reviewers_arg="-r $(IFS=,; echo "${reviewers[*]}")"
  fi

  # Construct and execute the gh command.
  local cmd="gh pr create -t \"${title}\" ${reviewers_arg} ${args[@]}"
  echo "$cmd"
  eval "$cmd"

  echo $(gh pr view --json url -q .url) | xclip -sel clip
  echo "url copied. now opening in browser"

  gh pr view --web
}

approve() {
  # take in a list of identifiers
  # as the args to this function, validate they're all integers
  # and then run gh pr review --approve for each of them
  # in succession. if one of them fails, then the function exits early

    if [ $# -lt 1 ]; then
        echo "must include pr ids";
        return 1;
    fi;

    local num_re='^[0-9]+$';
    local merge_re='merge$';
    local merge=0;

    if ! [[ "$1" =~ $num_re ]]; then
        if [[ "$1" =~ $merge_re ]]; then
            echo 'will set to automerge also';
            merge=1;
        else
            echo 'could not parse first argument';
            return 1;
        fi;
        shift 1;
    fi;

    local id;
    for id in "$@";
    do
        if ! [[ "$id" =~ $num_re ]]; then
            echo "invalid pr id: $id";
            return 1;
        fi;
    done;

    for id in "$@";
    do
        gh pr review "$id" --approve || return $?;
        if [ "$merge" -eq 1 ]; then
            gh pr merge "$id" --auto --squash || gh pr merge "$id" --squash || return $?;
        fi;
    done
}

