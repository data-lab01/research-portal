#!/bin/bash
#SBATCH --job-name=python-analysis
#SBATCH --partition=batch
#SBATCH --cpus-per-task=2
#SBATCH --mem=4G
#SBATCH --time=02:00:00            # the job is stopped after this time (up to 3 days: 3-00:00:00)
#SBATCH --output=%x-%j.out
##SBATCH --account=myproject       # remove one "#" to charge a project

module load python/3.12            # the Python of the notebooks
python analysis.py
