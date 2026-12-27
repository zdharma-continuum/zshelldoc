

export S_BODY=1
s_files=(
    {README,CHANGES}.md
    eval
    source
)
add-zsh-hook precmd s_reads
add-zsh-hook chpwd s_elsewhere
