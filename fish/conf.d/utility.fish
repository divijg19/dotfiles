if command -q clear
    abbr -a cls clear
end

if command -q eza
    abbr -a tree 'eza --tree --icons'
    abbr -a ls 'eza --icons --group-directories-first'
    abbr -a ll 'eza -lh --group-directories-first'
    abbr -a la 'eza -lah --group-directories-first'
else if command -q ls
    abbr -a ll 'ls -lh'
    abbr -a la 'ls -lah'
end

if command -q dust
    abbr -a d dust
    abbr -a d1 'dust -d 1'
    abbr -a d2 'dust -d 2'
    abbr -a d3 'dust -d 3'
end
if command -q dua
    abbr -a di 'dua i'
    abbr -a dih 'dua i ~'
end
