#!/usr/bin/env bash

if (($# == 1)); then
    tar -cvzf "$1.tar.gz" "$1"
else
    echo "Usage: compress <path>" >&2
    exit 1
fi
