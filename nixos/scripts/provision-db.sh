#!/bin/sh
set -e # Exit immediately if a command fails

# Create the database
influxdb3 create database mockloop_data

# You can add more commands here, like creating tables:
# influxdb3 create table ...
