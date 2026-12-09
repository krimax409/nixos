#!/usr/bin/env bash

for archive in "$@"; do
    tar -xvzf "$archive"
done
