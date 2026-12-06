#!/bin/bash
#SBATCH --job-name=octave-job
#SBATCH --partition=batch
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=01:00:00
#SBATCH --output=%x-%j.out
##SBATCH --account=myproject

module load octave
octave-cli analysis.m
