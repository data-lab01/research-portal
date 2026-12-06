#!/bin/bash
#SBATCH --job-name=array-runs
#SBATCH --partition=batch
#SBATCH --array=1-10%4             # runs 1 to 10, at most 4 at the same time
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=01:00:00
#SBATCH --output=%x-%A_%a.out      # one output file per run
##SBATCH --account=myproject

module load python/3.12
echo "Run ${SLURM_ARRAY_TASK_ID} of ${SLURM_ARRAY_TASK_COUNT}"
# e.g. one input per run:  python analysis.py "input-${SLURM_ARRAY_TASK_ID}.csv"
python -c "import random, os; random.seed(int(os.environ['SLURM_ARRAY_TASK_ID'])); print('result', sum(random.random() for _ in range(10**6)))"
