#!/bin/bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

TORRC="$HOME/.tor/torrc"
TORRC_BACKUP="$HOME/.tor/torrc.backup"
BRIDGE_LIST="/tmp/bridges_$(date +%s).txt"

show_help() {
    echo "========================================"
    echo "Bridge Cleaner - Tor Bridge Manager"
    echo "========================================"
    echo ""
    echo "Usage:"
    echo "  ./bridge-cleaner.sh"
    echo "  ./bridge-cleaner.sh -f bridges.txt"
    echo "  ./bridge-cleaner.sh -f bridges.txt -o cleaned.txt"
    echo ""
    echo "Options:"
    echo "  -h, --help      Show this help"
    echo "  -f, --file      Input file"
    echo "  -o, --output    Output file"
    echo ""
    echo "Examples:"
    echo "  ./bridge-cleaner.sh -f bridges.txt"
    echo "  cat bridges.txt | ./bridge-cleaner.sh"
}

INPUT_FILE=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            exit 0
            ;;
        -f|--file)
            INPUT_FILE="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        *)
            echo -e "${RED}Error: Unknown option $1${NC}"
            show_help
            exit 1
            ;;
    esac
done

clean_bridges() {
    awk 'NF {print "Bridge " $0}'
}

check_existing_bridges() {
    if [[ -f "$TORRC" ]]; then
        grep -E "^Bridge " "$TORRC" | head -1 || echo ""
    else
        echo ""
    fi
}

update_torrc() {
    local new_bridges="$1"
    local mode="$2"
    
    mkdir -p "$HOME/.tor"
    
    if [[ ! -f "$TORRC" ]]; then
        echo "# Tor Configuration" > "$TORRC"
        echo "UseBridges 1" >> "$TORRC"
        echo "ClientTransportPlugin obfs4 exec /usr/bin/obfs4proxy" >> "$TORRC"
        echo "ClientTransportPlugin webtunnel exec /usr/bin/webtunnel" >> "$TORRC"
        echo "" >> "$TORRC"
    fi
    
    cp "$TORRC" "$TORRC_BACKUP"
    
    if [[ "$mode" == "replace" ]]; then
        sed -i '/^Bridge /d' "$TORRC"
        echo "$new_bridges" >> "$TORRC"
        echo -e "${GREEN}Existing bridges replaced with new ones${NC}"
    else
        echo "$new_bridges" >> "$TORRC"
        echo -e "${GREEN}New bridges added to existing ones${NC}"
    fi
}

main() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${GREEN}Bridge Cleaner - Tor Bridge Manager${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
    
    local OUTPUT=""
    local count=0
    
    if [[ -n "$INPUT_FILE" ]]; then
        if [[ ! -f "$INPUT_FILE" ]]; then
            echo -e "${RED}Error: File $INPUT_FILE not found${NC}"
            exit 1
        fi
        echo -e "${YELLOW}Reading from: $INPUT_FILE${NC}"
        OUTPUT=$(cat "$INPUT_FILE" | clean_bridges)
        count=$(echo "$OUTPUT" | wc -l)
    else
        echo -e "${YELLOW}Paste your bridges and press Ctrl+D:${NC}"
        echo ""
        OUTPUT=$(cat | clean_bridges)
        count=$(echo "$OUTPUT" | wc -l)
    fi
    
    if [[ $count -eq 0 ]]; then
        echo -e "${RED}Error: No valid bridges found${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}Found $count bridge(s):${NC}"
    echo ""
    echo -e "${BLUE}----------------------------------------${NC}"
    echo "$OUTPUT"
    echo -e "${BLUE}----------------------------------------${NC}"
    echo ""
    
    echo -n -e "${CYAN}Do you want to use these bridges for Telegram and browser? [y/N]: ${NC}"
    read -r response
    
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}Bridges saved to clipboard only${NC}"
        
        if command -v xclip &> /dev/null; then
            echo "$OUTPUT" | xclip -selection clipboard
            echo -e "${GREEN}Copied to clipboard (xclip)${NC}"
        elif command -v pbcopy &> /dev/null; then
            echo "$OUTPUT" | pbcopy
            echo -e "${GREEN}Copied to clipboard (pbcopy)${NC}"
        elif command -v clip.exe &> /dev/null; then
            echo "$OUTPUT" | clip.exe
            echo -e "${GREEN}Copied to clipboard (clip.exe)${NC}"
        fi
        
        echo -e "${GREEN}Done!${NC}"
        exit 0
    fi
    
    if [[ -f "$TORRC" ]]; then
        existing=$(check_existing_bridges)
        if [[ -n "$existing" ]]; then
            echo -e "${YELLOW}Existing bridge found:${NC}"
            echo -e "${BLUE}$existing${NC}"
            echo ""
            echo -n -e "${CYAN}Replace existing bridge? [y/N]: ${NC}"
            read -r replace_response
            
            if [[ "$replace_response" =~ ^[Yy]$ ]]; then
                update_torrc "$OUTPUT" "replace"
            else
                update_torrc "$OUTPUT" "append"
            fi
        else
            update_torrc "$OUTPUT" "replace"
        fi
    else
        update_torrc "$OUTPUT" "replace"
    fi
    
    echo ""
    echo -e "${GREEN}Tor configuration updated successfully!${NC}"
    echo -e "${YELLOW}Starting Tor...${NC}"
    echo ""
    
    if command -v tor &> /dev/null; then
        echo -e "${CYAN}You can start Tor with:${NC}"
        echo -e "${GREEN}  tor &${NC}"
        echo -e "${GREEN}  or${NC}"
        echo -e "${GREEN}  tor${NC}"
        echo ""
        echo -e "${CYAN}After starting Tor, configure your apps:${NC}"
        echo -e "${GREEN}  Telegram: Settings -> Advanced -> Connection -> Use SOCKS5 Proxy${NC}"
        echo -e "${GREEN}  Host: 127.0.0.1${NC}"
        echo -e "${GREEN}  Port: 9050${NC}"
        echo -e "${GREEN}  Browser: Set SOCKS5 proxy to 127.0.0.1:9050${NC}"
        echo ""
        echo -e "${YELLOW}Note: Bridges are saved in $TORRC${NC}"
        echo -e "${YELLOW}Backup saved in $TORRC_BACKUP${NC}"
        
        echo ""
        echo -n -e "${CYAN}Start Tor now? [y/N]: ${NC}"
        read -r start_tor
        
        if [[ "$start_tor" =~ ^[Yy]$ ]]; then
            echo -e "${GREEN}Starting Tor in background...${NC}"
            tor &
            echo -e "${GREEN}Tor started with PID: $!${NC}"
            echo -e "${YELLOW}Wait a few seconds for Tor to connect...${NC}"
            sleep 3
            echo -e "${GREEN}Tor is running!${NC}"
        fi
    else
        echo -e "${RED}Tor is not installed. Install with:${NC}"
        echo -e "${YELLOW}  sudo apt install tor obfs4proxy${NC}"
        echo -e "${YELLOW}  or${NC}"
        echo -e "${YELLOW}  sudo dnf install tor obfs4${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}Done!${NC}"
}

main
