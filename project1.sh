sJobs=0
skJobs=0
totalPro=0
totalP=0
finalNetProfit=0

readJobs="jobs.txt"
temp="valid.txt"
> "$temp"

# check if file exists
if [ ! -e "$readJobs" ]; then
    echo "Error: Input file '$readJobs' not found."
    exit 1
fi

# check if empty
if [ ! -s "$readJobs" ]; then
    echo "Error: Input file '$readJobs' is empty."
    exit 1
fi

# parse and validate
while read -r line
do
    # skip comments
    if [[ "$line" =~ ^#.*$ ]]; then
        continue
    fi
    # skip empty lines
    if [ -z "$line" ]; then
        continue
    fi
    fields=($line)
    # check number of fields
    if [ ${#fields[@]} -ne 5 ]; then
        echo "Invalid record: $line"
        continue
    fi
    job_id=${fields[0]}
    deadline=${fields[1]}
    profit=${fields[2]}
    duration=${fields[3]}
    penalty=${fields[4]}
    # numeric validation
    if ! [[ "$deadline" =~ ^[0-9]+$ &&
            "$profit" =~ ^[0-9]+$ &&
            "$duration" =~ ^[0-9]+$ &&
            "$penalty" =~ ^[0-9]+$ ]]; then
        echo "Invalid numeric field in job $job_id"
        continue
    fi
    # positive integer validation
    if [ "$deadline" -le 0 ] ||
       [ "$duration" -le 0 ] ||
       [ "$penalty" -lt 0 ] ||
       [ "$profit" -lt 0 ]; then
        echo "Invalid values in job $job_id"
        continue
    fi
    # duration cannot exceed deadline
    if [ "$duration" -gt "$deadline" ]; then
        echo "Error: Job $job_id has duration > deadline"
        continue
    fi
    # profit zero check AFTER validation
    if [ "$profit" -eq 0 ]; then
        echo "Notice: Job $job_id has a profit of zero."
    fi
    echo "Valid Job: $job_id"
    # Calculate net value
    net_value=$((profit + penalty))
    # Store
    echo "$job_id $deadline $profit $duration $penalty $net_value" >> "$temp"
done < "$readJobs"

# duplicate ID check 
declare -A seen_ids
while read -r job_id deadline profit duration penalty net_value; do
    if [ -n "${seen_ids[$job_id]}" ]; then
        echo "Warning: Duplicate job ID '$job_id' found — skipping duplicate."
        sed -i "/^$job_id /d" "$temp"
    else
        seen_ids[$job_id]=1
    fi
done < "$temp"

# single job check
job_count=$(wc -l < "$temp")
if [ "$job_count" -eq 1 ]; then
    echo "Notice: Only a single job found in input."
fi

# all same deadline check
read -r first_job first_deadline rest < "$temp"
all_same=1
while read -r job_id deadline profit duration penalty net_value; do
    if [ "$deadline" -ne "$first_deadline" ]; then
        all_same=0
        break
    fi
done < "$temp"
if [ "$all_same" -eq 1 ]; then
    echo "Notice: All jobs share the same deadline ($first_deadline)."
fi

# find max deadline from clean temp
max_deadline=0
while read -r job_id deadline profit duration penalty net_value; do
    if [ "$deadline" -gt "$max_deadline" ]; then
        max_deadline=$deadline
    fi
done < "$temp"

# initialize all slots as empty
declare -a slots
for ((i=1; i<=max_deadline; i++)); do
    slots[$i]=""
done

#  process jobs in sorted order
while read -r job_id deadline profit duration penalty net_value; do
    placed=0

    for (( end=deadline; end>=duration; end-- )); do
        start=$(( end - duration + 1 ))
        block_free=1
        for (( s=start; s<=end; s++ )); do
            if [ -n "${slots[$s]}" ]; then
                block_free=0
                break
            fi
        done
        # assign or continue searching
        if [ "$block_free" -eq 1 ]; then
            for (( s=start; s<=end; s++ )); do
                slots[$s]=$job_id
            done
            placed=1
            break
        fi
    done

    if [ "$placed" -eq 0 ]; then
        echo "Job $job_id was SKIPPED"
        totalP=$((penalty + totalP))
        ((skJobs++))
    else
        echo "Job $job_id placed in slots $start to $end"
        totalPro=$((profit + totalPro))
        ((sJobs++))
    fi

done < <(sort -k6,6nr -k2,2n "$temp")

# calculate final net profit after loop
finalNetProfit=$((totalPro - totalP))

# output to screen
echo "Slot  Job"
for ((i=1; i<=max_deadline; i++)); do
    if [ -n "${slots[$i]}" ]; then
        echo "  $i      ${slots[$i]}"
    fi
done
echo "Total jobs considered : $((sJobs + skJobs))"
echo "Jobs scheduled        : $sJobs"
echo "Jobs skipped          : $skJobs"
echo "Total penalties       : $totalP"
echo "Final net profit      : $finalNetProfit"

# output to file
output_dir="output"
output_file="$output_dir/result.txt"
mkdir -p "$output_dir"
{
    echo "Timestamp  : $(date)"
    echo "Input file : $readJobs"
    echo "Slot   Job"
    for ((i=1; i<=max_deadline; i++)); do
        if [ -n "${slots[$i]}" ]; then
            echo "  $i      ${slots[$i]}"
        fi
    done
    echo "Total jobs considered : $((sJobs + skJobs))"
    echo "Jobs scheduled        : $sJobs"
    echo "Jobs skipped          : $skJobs"
    echo "Total penalties       : $totalP"
    echo "Final net profit      : $finalNetProfit"
} > "$output_file"

echo "Results written to $output_file"
