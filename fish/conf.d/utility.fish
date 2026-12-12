if command -q clear
    abbr -a cls clear
end

# Directory listing and traversal
if command -q eza
    abbr -a tree 'eza --tree --icons=auto --group-directories-first'
    abbr -a ls 'eza --icons=auto --group-directories-first'
    abbr -a ll 'eza -lh --icons=auto --group-directories-first'
    abbr -a la 'eza -lah --icons=auto --group-directories-first'
else
    if command -q tree
        abbr -a tree 'tree --dirsfirst'
    end

    if command -q ls
        abbr -a ls 'ls --color=auto --group-directories-first'
        abbr -a ll 'ls -lh --color=auto --group-directories-first'
        abbr -a la 'ls -lah --color=auto --group-directories-first'
    end
end

# Disk usage
if command -q dust
    abbr -a d dust
    abbr -a d1 'dust -d 1'
    abbr -a d2 'dust -d 2'
    abbr -a d3 'dust -d 3'
else if command -q du
    abbr -a d 'du -h --max-depth=1'
    abbr -a d1 'du -h --max-depth=1'
    abbr -a d2 'du -h --max-depth=2'
    abbr -a d3 'du -h --max-depth=3'
end

# Interactive disk usage
if command -q dua
    abbr -a di 'dua i'
    abbr -a dih 'dua i ~'
end
