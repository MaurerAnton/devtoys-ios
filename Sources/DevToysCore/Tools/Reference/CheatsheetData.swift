// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct CheatCommand: Equatable, Sendable {
    public let title: String
    public let command: String
    public let description: String
}

public struct CheatCategory: Equatable, Sendable {
    public let name: String
    public let commands: [CheatCommand]
}

public struct Cheatsheet: Equatable, Sendable {
    public let title: String
    public let categories: [CheatCategory]
}

public let cheatsheets: [Cheatsheet] = [
    Cheatsheet(title: "Git", categories: [
        CheatCategory(name: "Basics", commands: [
            CheatCommand(title: "Clone", command: "git clone <url>", description: "Clone an existing remote repository into a new local directory."),
            CheatCommand(title: "Initialize", command: "git init", description: "Create an empty Git repository or reinitialize an existing one."),
            CheatCommand(title: "Add changes", command: "git add .", description: "Stage all modified and new files in the current directory for the next commit."),
            CheatCommand(title: "Commit", command: "git commit -m \"Message\"", description: "Record changes to the repository with a descriptive message."),
            CheatCommand(title: "Status", command: "git status", description: "Show the working tree status (staged, unstaged, and untracked files)."),
            CheatCommand(title: "Log", command: "git log --oneline", description: "Show the commit history in a compact, single-line format."),
            CheatCommand(title: "Diff", command: "git diff", description: "Show unstaged changes (working tree vs. index). Use 'git diff --staged' for staged changes."),
        ]),
        CheatCategory(name: "Branching & merging", commands: [
            CheatCommand(title: "Create branch", command: "git checkout -b <name>", description: "Create a new branch and immediately switch to it."),
            CheatCommand(title: "Switch branch", command: "git checkout <name>", description: "Switch the working tree to the specified branch."),
            CheatCommand(title: "List branches", command: "git branch -a", description: "List all local and remote-tracking branches."),
            CheatCommand(title: "Merge", command: "git merge <branch>", description: "Merge the specified branch's history into the current branch."),
            CheatCommand(title: "Delete branch", command: "git branch -d <name>", description: "Delete the specified local branch safely (prevents deleting unmerged changes)."),
        ]),
        CheatCategory(name: "Remote", commands: [
            CheatCommand(title: "Add remote", command: "git remote add origin <url>", description: "Add a new remote repository to track."),
            CheatCommand(title: "Fetch", command: "git fetch", description: "Download objects and refs from another repository without merging them."),
            CheatCommand(title: "Pull", command: "git pull origin <branch>", description: "Fetch from and integrate with another repository or a local branch."),
            CheatCommand(title: "Push", command: "git push origin <branch>", description: "Update remote refs along with associated objects."),
        ]),
        CheatCategory(name: "Undoing", commands: [
            CheatCommand(title: "Soft reset", command: "git reset --soft HEAD~1", description: "Undo the last commit but keep the changes staged in your working directory."),
            CheatCommand(title: "Hard reset", command: "git reset --hard HEAD~1", description: "Completely discard the last commit and all uncommitted changes."),
            CheatCommand(title: "Revert", command: "git revert <commit>", description: "Create a new commit that undoes the changes from a previous commit safely."),
            CheatCommand(title: "Discard file", command: "git restore <file>", description: "Discard local modifications to a specific file in the working directory."),
        ]),
        CheatCategory(name: "Stashing", commands: [
            CheatCommand(title: "Stash changes", command: "git stash", description: "Temporarily save uncommitted changes and revert the working directory to match the HEAD commit."),
            CheatCommand(title: "Apply stash", command: "git stash pop", description: "Apply the most recently stashed changes and remove them from the stash list."),
            CheatCommand(title: "List stashes", command: "git stash list", description: "Show all currently stashed changes."),
        ]),
        CheatCategory(name: "History & rewriting", commands: [
            CheatCommand(title: "Amend last commit", command: "git commit --amend --no-edit", description: "Add the staged changes to the last commit and keep its message."),
            CheatCommand(title: "Interactive rebase", command: "git rebase -i HEAD~<n>", description: "Reorder, squash, reword or drop the last n commits."),
            CheatCommand(title: "Rebase onto branch", command: "git rebase <branch>", description: "Replay the current branch's commits on top of another branch."),
            CheatCommand(title: "Cherry-pick", command: "git cherry-pick <commit>", description: "Apply the changes from one existing commit onto the current branch."),
            CheatCommand(title: "Reflog", command: "git reflog", description: "Show where HEAD has pointed recently. Use it to recover lost commits."),
            CheatCommand(title: "Blame", command: "git blame <file>", description: "Show which commit and author last changed each line of a file."),
        ]),
        CheatCategory(name: "Bisect", commands: [
            CheatCommand(title: "Start bisect", command: "git bisect start <bad> <good>", description: "Binary-search the history between a bad and a good commit."),
            CheatCommand(title: "Mark good / bad", command: "git bisect good", description: "Mark the checked-out commit as good. Use 'git bisect bad' for a bad one."),
            CheatCommand(title: "Automate bisect", command: "git bisect run <script>", description: "Run a script on each step; exit code 0 means good."),
            CheatCommand(title: "End bisect", command: "git bisect reset", description: "Stop bisecting and return to the original branch."),
        ]),
        CheatCategory(name: "Tags & worktrees", commands: [
            CheatCommand(title: "Annotated tag", command: "git tag -a <tag> -m \"Message\"", description: "Create an annotated tag on the current commit."),
            CheatCommand(title: "Push tags", command: "git push origin --tags", description: "Push all local tags to the remote."),
            CheatCommand(title: "Delete remote tag", command: "git push origin --delete <tag>", description: "Remove a tag from the remote repository."),
            CheatCommand(title: "Add worktree", command: "git worktree add ../<dir> <branch>", description: "Check out a branch into a second working directory."),
            CheatCommand(title: "List worktrees", command: "git worktree list", description: "Show all working directories linked to this repository."),
            CheatCommand(title: "Remove worktree", command: "git worktree remove <dir>", description: "Delete a linked working directory."),
        ]),
    ]),
    Cheatsheet(title: "Linux / Bash", categories: [
        CheatCategory(name: "File system", commands: [
            CheatCommand(title: "List files", command: "ls -lah", description: "List files and directories in long format, including hidden files and human-readable sizes."),
            CheatCommand(title: "Change directory", command: "cd /path/to/dir", description: "Change the current working directory."),
            CheatCommand(title: "Print working directory", command: "pwd", description: "Print the absolute path of the current working directory."),
            CheatCommand(title: "Make directory", command: "mkdir -p dir/sub", description: "Create directories and any necessary parent directories."),
            CheatCommand(title: "Remove directory", command: "rm -rf <dir>", description: "Forcefully remove a directory and its contents recursively. Use with caution."),
            CheatCommand(title: "Copy", command: "cp -r <src> <dest>", description: "Copy files and directories recursively."),
            CheatCommand(title: "Move / rename", command: "mv <src> <dest>", description: "Move or rename files and directories."),
            CheatCommand(title: "Find file", command: "find . -name \"*.txt\"", description: "Search for files by name within the current directory hierarchy."),
        ]),
        CheatCategory(name: "Process management", commands: [
            CheatCommand(title: "List processes", command: "ps aux", description: "Display a snapshot of all currently running processes."),
            CheatCommand(title: "Interactive monitor", command: "top", description: "Display real-time system summary and running processes (use htop if available)."),
            CheatCommand(title: "Kill by PID", command: "kill -9 <pid>", description: "Forcefully terminate a process using its Process ID."),
            CheatCommand(title: "Kill by name", command: "killall <name>", description: "Kill all processes matching a specific name."),
            CheatCommand(title: "Background job", command: "<command> &", description: "Run a command in the background, freeing up the terminal."),
        ]),
        CheatCategory(name: "Networking", commands: [
            CheatCommand(title: "Ping", command: "ping <host>", description: "Send ICMP ECHO_REQUEST to network hosts to check connectivity."),
            CheatCommand(title: "Open ports", command: "ss -tulpn", description: "Show listening TCP and UDP ports and the process behind each (needs sudo for other users' processes)."),
            CheatCommand(title: "Download file", command: "wget <url>", description: "Download a file from the internet via HTTP, HTTPS, or FTP."),
            CheatCommand(title: "HTTP request", command: "curl -X GET <url>", description: "Transfer data from or to a server using HTTP."),
        ]),
        CheatCategory(name: "System & archives", commands: [
            CheatCommand(title: "Disk space", command: "df -h", description: "Show file system disk space usage in human-readable format."),
            CheatCommand(title: "Memory usage", command: "free -m", description: "Display amount of free and used memory in the system in megabytes."),
            CheatCommand(title: "Create tarball", command: "tar -czvf archive.tar.gz /dir", description: "Compress a directory into a gzip-compressed tar archive."),
            CheatCommand(title: "Extract tarball", command: "tar -xzvf archive.tar.gz", description: "Extract a gzip-compressed tar archive into the current directory."),
        ]),
    ]),
    Cheatsheet(title: "SSH", categories: [
        CheatCategory(name: "Keys", commands: [
            CheatCommand(title: "Generate key", command: "ssh-keygen -t ed25519 -C \"<email>\"", description: "Create a new Ed25519 key pair in ~/.ssh."),
            CheatCommand(title: "Install public key", command: "ssh-copy-id <user>@<host>", description: "Append your public key to the server's authorized_keys."),
            CheatCommand(title: "Add key to agent", command: "ssh-add ~/.ssh/id_ed25519", description: "Load a private key into ssh-agent so you type the passphrase once."),
            CheatCommand(title: "Key fingerprint", command: "ssh-keygen -lf ~/.ssh/id_ed25519.pub", description: "Show the fingerprint of a public key."),
            CheatCommand(title: "Forget host key", command: "ssh-keygen -R <host>", description: "Remove a host from known_hosts after its key changed."),
        ]),
        CheatCategory(name: "Connecting", commands: [
            CheatCommand(title: "Connect", command: "ssh <user>@<host>", description: "Open a shell on a remote host."),
            CheatCommand(title: "Custom port", command: "ssh -p <port> <user>@<host>", description: "Connect to an SSH server that is not on port 22."),
            CheatCommand(title: "Specific key", command: "ssh -i <keyfile> <user>@<host>", description: "Authenticate with a given private key file."),
            CheatCommand(title: "Jump host", command: "ssh -J <jump> <user>@<host>", description: "Connect through a bastion host."),
            CheatCommand(title: "Run one command", command: "ssh <user>@<host> '<command>'", description: "Run a command remotely and print its output."),
        ]),
        CheatCategory(name: "Tunnels", commands: [
            CheatCommand(title: "Local forward", command: "ssh -L 8080:localhost:80 <user>@<host>", description: "Local port 8080 reaches port 80 on the server."),
            CheatCommand(title: "Remote forward", command: "ssh -R 9000:localhost:3000 <user>@<host>", description: "Server port 9000 reaches port 3000 on your machine."),
            CheatCommand(title: "SOCKS proxy", command: "ssh -D 1080 -N <user>@<host>", description: "Start a SOCKS5 proxy on local port 1080 through the server."),
            CheatCommand(title: "Tunnel only", command: "ssh -fN -L 5432:localhost:5432 <user>@<host>", description: "Keep a tunnel open in the background without a shell."),
        ]),
        CheatCategory(name: "Copying files", commands: [
            CheatCommand(title: "Upload with scp", command: "scp <file> <user>@<host>:<path>", description: "Copy a local file to the remote host."),
            CheatCommand(title: "Download with scp", command: "scp -r <user>@<host>:<path> .", description: "Copy a remote file or directory to the current directory."),
            CheatCommand(title: "Sync with rsync", command: "rsync -avz --progress <src>/ <user>@<host>:<dest>/", description: "Copy only changed files, compressed, with progress."),
            CheatCommand(title: "Mirror with rsync", command: "rsync -avz --delete <src>/ <user>@<host>:<dest>/", description: "Make the destination identical, deleting extra files."),
            CheatCommand(title: "Dry run", command: "rsync -avzn <src>/ <user>@<host>:<dest>/", description: "Show what rsync would transfer without changing anything."),
        ]),
        CheatCategory(name: "Config file", commands: [
            CheatCommand(title: "Host entry", command: "Host <alias>\n    HostName <host>\n    User <user>\n    Port 22\n    IdentityFile ~/.ssh/id_ed25519", description: "Add to ~/.ssh/config, then connect with 'ssh <alias>'."),
            CheatCommand(title: "Keep alive", command: "ServerAliveInterval 60", description: "Add under a Host entry to stop idle connections from dropping."),
        ]),
    ]),
    Cheatsheet(title: "tmux", categories: [
        CheatCategory(name: "Sessions", commands: [
            CheatCommand(title: "New session", command: "tmux new -s <name>", description: "Start a named session."),
            CheatCommand(title: "List sessions", command: "tmux ls", description: "List running sessions."),
            CheatCommand(title: "Attach", command: "tmux attach -t <name>", description: "Reattach to a running session."),
            CheatCommand(title: "Detach", command: "Ctrl+b d", description: "Leave the session running in the background."),
            CheatCommand(title: "Kill session", command: "tmux kill-session -t <name>", description: "End a session and all its windows."),
        ]),
        CheatCategory(name: "Windows & panes", commands: [
            CheatCommand(title: "New window", command: "Ctrl+b c", description: "Open a new window in the session."),
            CheatCommand(title: "Next / previous window", command: "Ctrl+b n / Ctrl+b p", description: "Cycle through the windows."),
            CheatCommand(title: "Rename window", command: "Ctrl+b ,", description: "Give the current window a name."),
            CheatCommand(title: "Split left/right", command: "Ctrl+b %", description: "Split the pane into two side by side."),
            CheatCommand(title: "Split top/bottom", command: "Ctrl+b \"", description: "Split the pane into two stacked panes."),
            CheatCommand(title: "Move between panes", command: "Ctrl+b arrow", description: "Focus the pane in the arrow's direction."),
            CheatCommand(title: "Zoom pane", command: "Ctrl+b z", description: "Toggle the current pane to full screen."),
            CheatCommand(title: "Scroll mode", command: "Ctrl+b [", description: "Scroll back and copy text. Press q to leave."),
        ]),
    ]),
    Cheatsheet(title: "systemd", categories: [
        CheatCategory(name: "Services", commands: [
            CheatCommand(title: "Status", command: "systemctl status <unit>", description: "Show whether a service runs, plus its latest log lines."),
            CheatCommand(title: "Restart", command: "sudo systemctl restart <unit>", description: "Stop and start a service. Use start or stop on their own too."),
            CheatCommand(title: "Enable at boot", command: "sudo systemctl enable --now <unit>", description: "Start a service now and at every boot."),
            CheatCommand(title: "Disable", command: "sudo systemctl disable --now <unit>", description: "Stop a service and keep it from starting at boot."),
            CheatCommand(title: "Running services", command: "systemctl list-units --type=service --state=running", description: "List the services that are running."),
            CheatCommand(title: "Failed units", command: "systemctl --failed", description: "List units that failed to start."),
            CheatCommand(title: "Reload unit files", command: "sudo systemctl daemon-reload", description: "Pick up edited unit files."),
            CheatCommand(title: "Show unit file", command: "systemctl cat <unit>", description: "Print the unit file and its drop-ins."),
        ]),
        CheatCategory(name: "journalctl", commands: [
            CheatCommand(title: "Follow a service", command: "journalctl -u <unit> -f", description: "Stream a service's log as it is written."),
            CheatCommand(title: "Since a time", command: "journalctl -u <unit> --since \"1 hour ago\"", description: "Show a service's log for the last hour."),
            CheatCommand(title: "Errors this boot", command: "journalctl -b -p err", description: "Show error-level messages since the last boot."),
            CheatCommand(title: "Kernel messages", command: "journalctl -k", description: "Show kernel messages, like dmesg."),
            CheatCommand(title: "Disk usage", command: "journalctl --disk-usage", description: "Show how much space the journal uses."),
            CheatCommand(title: "Trim the journal", command: "sudo journalctl --vacuum-time=7d", description: "Delete journal entries older than 7 days."),
        ]),
    ]),
    Cheatsheet(title: "curl", categories: [
        CheatCategory(name: "Requests", commands: [
            CheatCommand(title: "Show headers too", command: "curl -i <url>", description: "Print the response headers and the body."),
            CheatCommand(title: "Headers only", command: "curl -I <url>", description: "Send a HEAD request and print only the headers."),
            CheatCommand(title: "Follow redirects", command: "curl -L <url>", description: "Follow 3xx redirects to the final URL."),
            CheatCommand(title: "POST JSON", command: "curl -X POST -H \"Content-Type: application/json\" -d '{\"key\":\"value\"}' <url>", description: "Send a JSON body."),
            CheatCommand(title: "Bearer token", command: "curl -H \"Authorization: Bearer <token>\" <url>", description: "Call an API with a bearer token."),
            CheatCommand(title: "Basic auth", command: "curl -u <user>:<password> <url>", description: "Send HTTP basic authentication."),
            CheatCommand(title: "Upload a file", command: "curl -F \"file=@<path>\" <url>", description: "Send a multipart/form-data upload."),
        ]),
        CheatCategory(name: "Files & debugging", commands: [
            CheatCommand(title: "Save to file", command: "curl -o <file> <url>", description: "Write the body to a named file."),
            CheatCommand(title: "Keep remote name", command: "curl -O <url>", description: "Save the file under its name from the URL."),
            CheatCommand(title: "Resume download", command: "curl -C - -O <url>", description: "Continue an interrupted download."),
            CheatCommand(title: "Verbose", command: "curl -v <url>", description: "Show the TLS handshake, request and response headers."),
            CheatCommand(title: "Skip TLS check", command: "curl -k <url>", description: "Accept invalid certificates. For local testing only."),
            CheatCommand(title: "Pin host to IP", command: "curl --resolve <host>:443:<ip> https://<host>/", description: "Send the request to a chosen IP without editing DNS."),
            CheatCommand(title: "Status and timing", command: "curl -s -o /dev/null -w \"%{http_code} %{time_total}s\\n\" <url>", description: "Print only the status code and total time."),
        ]),
    ]),
    Cheatsheet(title: "jq", categories: [
        CheatCategory(name: "Reading", commands: [
            CheatCommand(title: "Pretty print", command: "jq . <file>", description: "Format JSON with indentation and colors."),
            CheatCommand(title: "Compact", command: "jq -c . <file>", description: "Print each JSON value on one line."),
            CheatCommand(title: "Field", command: "jq '.key' <file>", description: "Extract one field."),
            CheatCommand(title: "Array item", command: "jq '.items[0]' <file>", description: "Get the first element of an array."),
            CheatCommand(title: "Raw string", command: "jq -r '.name' <file>", description: "Print strings without quotes."),
            CheatCommand(title: "Keys and length", command: "jq 'keys, length' <file>", description: "List an object's keys and count its entries."),
        ]),
        CheatCategory(name: "Filtering & shaping", commands: [
            CheatCommand(title: "Filter items", command: "jq '.[] | select(.age > 30)' <file>", description: "Keep the array items that match a condition."),
            CheatCommand(title: "Map a field", command: "jq 'map(.name)' <file>", description: "Turn an array of objects into an array of one field."),
            CheatCommand(title: "Pick fields", command: "jq '[.[] | {id, name}]' <file>", description: "Build smaller objects with only some fields."),
            CheatCommand(title: "Group", command: "jq 'group_by(.type)' <file>", description: "Group array items by a field."),
            CheatCommand(title: "Pass a variable", command: "jq --arg v \"<value>\" '.[] | select(.id == $v)' <file>", description: "Use a shell value inside a filter."),
            CheatCommand(title: "Merge files", command: "jq -s '.' <file1> <file2>", description: "Read several inputs into one array."),
            CheatCommand(title: "To CSV", command: "jq -r '.[] | [.id, .name] | @csv' <file>", description: "Print array items as CSV rows."),
        ]),
    ]),
    Cheatsheet(title: "OpenSSL", categories: [
        CheatCategory(name: "Certificates", commands: [
            CheatCommand(title: "Inspect certificate", command: "openssl x509 -in <cert.pem> -noout -text", description: "Show all fields of a PEM certificate."),
            CheatCommand(title: "Validity dates", command: "openssl x509 -in <cert.pem> -noout -dates", description: "Show when a certificate starts and expires."),
            CheatCommand(title: "Fingerprint", command: "openssl x509 -in <cert.pem> -noout -fingerprint -sha256", description: "Show the SHA-256 fingerprint."),
            CheatCommand(title: "Server certificate", command: "openssl s_client -connect <host>:443 -servername <host>", description: "Open a TLS connection and print the server's chain."),
            CheatCommand(title: "DER to PEM", command: "openssl x509 -inform der -in <cert.der> -out <cert.pem>", description: "Convert a binary certificate to PEM."),
        ]),
        CheatCategory(name: "Keys & requests", commands: [
            CheatCommand(title: "RSA key", command: "openssl genrsa -out <key.pem> 4096", description: "Generate a 4096-bit RSA private key."),
            CheatCommand(title: "Ed25519 key", command: "openssl genpkey -algorithm ed25519 -out <key.pem>", description: "Generate an Ed25519 private key."),
            CheatCommand(title: "Public key", command: "openssl pkey -in <key.pem> -pubout", description: "Print the public key of a private key."),
            CheatCommand(title: "Signing request", command: "openssl req -new -key <key.pem> -out <csr.pem>", description: "Create a CSR to send to a certificate authority."),
            CheatCommand(title: "Inspect request", command: "openssl req -in <csr.pem> -noout -text", description: "Show the fields of a CSR."),
            CheatCommand(title: "Self-signed cert", command: "openssl req -x509 -newkey rsa:4096 -nodes -keyout key.pem -out cert.pem -days 365 -subj \"/CN=localhost\"", description: "Create a key and a self-signed certificate in one step."),
            CheatCommand(title: "PKCS#12 bundle", command: "openssl pkcs12 -export -inkey <key.pem> -in <cert.pem> -out <bundle.p12>", description: "Pack a key and certificate into one .p12 file."),
        ]),
        CheatCategory(name: "Utilities", commands: [
            CheatCommand(title: "Random bytes", command: "openssl rand -hex 32", description: "Print 32 random bytes as hex."),
            CheatCommand(title: "File hash", command: "openssl dgst -sha256 <file>", description: "Compute a file's SHA-256 digest."),
            CheatCommand(title: "Base64 encode", command: "openssl base64 -in <file>", description: "Encode a file as Base64."),
        ]),
    ]),
    Cheatsheet(title: "Docker", categories: [
        CheatCategory(name: "Containers", commands: [
            CheatCommand(title: "Run detached", command: "docker run -d -p 80:80 <image>", description: "Run a container in the background and map port 80."),
            CheatCommand(title: "List running", command: "docker ps", description: "List all currently running containers."),
            CheatCommand(title: "List all", command: "docker ps -a", description: "List all containers, including stopped ones."),
            CheatCommand(title: "Stop container", command: "docker stop <id>", description: "Gracefully stop a running container."),
            CheatCommand(title: "Remove container", command: "docker rm -f <id>", description: "Forcefully remove a running or stopped container."),
            CheatCommand(title: "View logs", command: "docker logs -f <id>", description: "Fetch and follow the logs of a container."),
            CheatCommand(title: "Execute shell", command: "docker exec -it <id> /bin/sh", description: "Run an interactive shell session inside a running container."),
        ]),
        CheatCategory(name: "Images", commands: [
            CheatCommand(title: "List images", command: "docker images", description: "List all locally available Docker images."),
            CheatCommand(title: "Remove image", command: "docker rmi <id>", description: "Remove a specific image from the local storage."),
            CheatCommand(title: "Build image", command: "docker build -t <name>:<tag> .", description: "Build an image from a Dockerfile in the current directory."),
            CheatCommand(title: "Pull image", command: "docker pull <image>", description: "Download an image from a container registry."),
            CheatCommand(title: "Prune system", command: "docker system prune -a", description: "Remove all unused containers, networks, images, and optionally, volumes."),
        ]),
        CheatCategory(name: "Docker Compose", commands: [
            CheatCommand(title: "Start services", command: "docker compose up -d", description: "Create and start containers defined in compose.yaml or docker-compose.yml in the background."),
            CheatCommand(title: "Stop services", command: "docker compose down", description: "Stop and remove containers and networks. Add -v to also remove volumes, --rmi all to remove images."),
            CheatCommand(title: "View Compose logs", command: "docker compose logs -f", description: "Follow log output from services defined in the compose file."),
        ]),
    ]),
    Cheatsheet(title: "Kubernetes", categories: [
        CheatCategory(name: "Pods", commands: [
            CheatCommand(title: "List pods", command: "kubectl get pods -A", description: "List all pods in all namespaces."),
            CheatCommand(title: "Describe pod", command: "kubectl describe pod <name>", description: "Show detailed information about a specific pod."),
            CheatCommand(title: "Delete pod", command: "kubectl delete pod <name>", description: "Delete a pod by name."),
            CheatCommand(title: "Pod logs", command: "kubectl logs <name> -f", description: "Follow the logs of a container in a pod."),
            CheatCommand(title: "Execute in pod", command: "kubectl exec -it <name> -- /bin/sh", description: "Execute an interactive shell inside a running pod."),
        ]),
        CheatCategory(name: "Deployments & services", commands: [
            CheatCommand(title: "List deployments", command: "kubectl get deployments", description: "List all deployments in the current namespace."),
            CheatCommand(title: "Scale deployment", command: "kubectl scale deployment <name> --replicas=3", description: "Adjust the number of replicas running for a deployment."),
            CheatCommand(title: "Rollout status", command: "kubectl rollout status deployment/<name>", description: "Check the progress of a deployment rollout."),
            CheatCommand(title: "List services", command: "kubectl get svc", description: "List all services in the current namespace."),
            CheatCommand(title: "Port forward", command: "kubectl port-forward svc/<name> 8080:80", description: "Forward a local port to a port on a Kubernetes service."),
        ]),
        CheatCategory(name: "Cluster", commands: [
            CheatCommand(title: "Cluster info", command: "kubectl cluster-info", description: "Display cluster endpoint and configuration information."),
            CheatCommand(title: "List nodes", command: "kubectl get nodes", description: "List all nodes participating in the cluster."),
            CheatCommand(title: "Change context", command: "kubectl config use-context <name>", description: "Switch between different cluster contexts."),
        ]),
    ]),
    Cheatsheet(title: "Helm", categories: [
        CheatCategory(name: "Repositories", commands: [
            CheatCommand(title: "Add repo", command: "helm repo add <name> <url>", description: "Register a chart repository."),
            CheatCommand(title: "Update repos", command: "helm repo update", description: "Fetch the latest chart lists."),
            CheatCommand(title: "Search charts", command: "helm search repo <keyword>", description: "Find charts in the added repositories."),
            CheatCommand(title: "Default values", command: "helm show values <chart>", description: "Print a chart's configurable values."),
        ]),
        CheatCategory(name: "Releases", commands: [
            CheatCommand(title: "Install", command: "helm install <release> <chart> -n <namespace> --create-namespace", description: "Install a chart as a named release."),
            CheatCommand(title: "Install or upgrade", command: "helm upgrade --install <release> <chart> -f values.yaml", description: "Install, or upgrade if the release exists."),
            CheatCommand(title: "List releases", command: "helm list -A", description: "List releases in all namespaces."),
            CheatCommand(title: "Release history", command: "helm history <release>", description: "Show the revisions of a release."),
            CheatCommand(title: "Roll back", command: "helm rollback <release> <revision>", description: "Return a release to an earlier revision."),
            CheatCommand(title: "Uninstall", command: "helm uninstall <release>", description: "Remove a release and its resources."),
            CheatCommand(title: "Render locally", command: "helm template <release> <chart>", description: "Print the manifests without installing them."),
        ]),
    ]),
    Cheatsheet(title: "Gradle / Android", categories: [
        CheatCategory(name: "Builds", commands: [
            CheatCommand(title: "List tasks", command: "./gradlew tasks", description: "Show the tasks you can run."),
            CheatCommand(title: "Debug APK", command: "./gradlew assembleDebug", description: "Build a debug APK."),
            CheatCommand(title: "Release APK", command: "./gradlew assembleRelease", description: "Build a release APK."),
            CheatCommand(title: "Release bundle", command: "./gradlew bundleRelease", description: "Build an Android App Bundle (.aab)."),
            CheatCommand(title: "Install on device", command: "./gradlew installDebug", description: "Build and install the debug APK over ADB."),
            CheatCommand(title: "Unit tests", command: "./gradlew testDebugUnitTest", description: "Run the JVM unit tests."),
            CheatCommand(title: "Device tests", command: "./gradlew connectedAndroidTest", description: "Run instrumented tests on a connected device."),
            CheatCommand(title: "Lint", command: "./gradlew lintDebug", description: "Run Android lint and write an HTML report."),
            CheatCommand(title: "Clean", command: "./gradlew clean", description: "Delete the build directories."),
        ]),
        CheatCategory(name: "Diagnostics", commands: [
            CheatCommand(title: "Signing report", command: "./gradlew signingReport", description: "Show the SHA-1 and SHA-256 of each signing config."),
            CheatCommand(title: "Dependency tree", command: "./gradlew :app:dependencies --configuration releaseRuntimeClasspath", description: "Print the resolved dependency tree."),
            CheatCommand(title: "Why this version", command: "./gradlew :app:dependencyInsight --dependency <name> --configuration releaseRuntimeClasspath", description: "Explain why a dependency resolved to its version."),
            CheatCommand(title: "Stack trace", command: "./gradlew <task> --stacktrace", description: "Show the full stack trace of a build failure."),
            CheatCommand(title: "Stop daemons", command: "./gradlew --stop", description: "Stop all Gradle daemons."),
            CheatCommand(title: "Update wrapper", command: "./gradlew wrapper --gradle-version <version>", description: "Change the project's Gradle version."),
        ]),
        CheatCategory(name: "Signing", commands: [
            CheatCommand(title: "New keystore", command: "keytool -genkeypair -v -keystore <file>.jks -alias <alias> -keyalg RSA -keysize 4096 -validity 10000", description: "Create an upload or release keystore."),
            CheatCommand(title: "Inspect keystore", command: "keytool -list -v -keystore <file>.jks", description: "Show the keys and certificate fingerprints."),
            CheatCommand(title: "Verify APK", command: "apksigner verify --print-certs <app.apk>", description: "Check an APK's signature and print its certificates."),
        ]),
    ]),
    Cheatsheet(title: "Regex", categories: [
        CheatCategory(name: "Character classes", commands: [
            CheatCommand(title: "Any character", command: ".", description: "Matches any single character except newline."),
            CheatCommand(title: "Digit", command: "\\d", description: "Matches any digit (equivalent to [0-9])."),
            CheatCommand(title: "Word character", command: "\\w", description: "Matches any alphanumeric character or underscore (equivalent to [a-zA-Z0-9_])."),
            CheatCommand(title: "Whitespace", command: "\\s", description: "Matches any whitespace character (space, tab, newline)."),
            CheatCommand(title: "Negated classes", command: "\\D, \\W, \\S", description: "Matches non-digit, non-word, or non-whitespace characters respectively."),
        ]),
        CheatCategory(name: "Quantifiers", commands: [
            CheatCommand(title: "Zero or more", command: "*", description: "Matches the preceding element zero or more times."),
            CheatCommand(title: "One or more", command: "+", description: "Matches the preceding element one or more times."),
            CheatCommand(title: "Optional", command: "?", description: "Matches the preceding element zero or one time."),
            CheatCommand(title: "Exact count", command: "{N}", description: "Matches exactly N occurrences of the preceding element."),
            CheatCommand(title: "Range count", command: "{N,M}", description: "Matches between N and M occurrences of the preceding element."),
        ]),
        CheatCategory(name: "Anchors & boundaries", commands: [
            CheatCommand(title: "Start of string", command: "^", description: "Matches the beginning of the string or line."),
            CheatCommand(title: "End of string", command: "$", description: "Matches the end of the string or line."),
            CheatCommand(title: "Word boundary", command: "\\b", description: "Matches a position between a word character and a non-word character."),
        ]),
        CheatCategory(name: "Groups", commands: [
            CheatCommand(title: "Capture group", command: "(abc)", description: "Groups multiple tokens together and creates a capture group for extracting text."),
            CheatCommand(title: "Non-capturing group", command: "(?:abc)", description: "Groups tokens together without creating a capture group."),
            CheatCommand(title: "Alternation", command: "a|b", description: "Matches either the pattern 'a' or the pattern 'b' (Boolean OR)."),
        ]),
    ]),
    Cheatsheet(title: "Vim", categories: [
        CheatCategory(name: "Modes & exiting", commands: [
            CheatCommand(title: "Insert mode", command: "i", description: "Enter Insert mode before the cursor."),
            CheatCommand(title: "Normal mode", command: "Esc", description: "Exit Insert or Visual mode and return to Normal mode."),
            CheatCommand(title: "Save (write)", command: ":w", description: "Save the current file."),
            CheatCommand(title: "Quit", command: ":q", description: "Quit Vim (fails if there are unsaved changes)."),
            CheatCommand(title: "Save & quit", command: ":wq", description: "Save the current file and quit Vim."),
            CheatCommand(title: "Force quit", command: ":q!", description: "Quit Vim immediately and discard any unsaved changes."),
        ]),
        CheatCategory(name: "Navigation", commands: [
            CheatCommand(title: "Basic movement", command: "h j k l", description: "Move cursor left, down, up, and right respectively."),
            CheatCommand(title: "Word forward", command: "w", description: "Move forward to the beginning of the next word."),
            CheatCommand(title: "Word backward", command: "b", description: "Move backward to the beginning of the previous word."),
            CheatCommand(title: "Start/end of line", command: "0 / $", description: "Move to the very beginning (0) or end ($) of the current line."),
            CheatCommand(title: "File top/bottom", command: "gg / G", description: "Move to the first line (gg) or the last line (G) of the document."),
        ]),
        CheatCategory(name: "Editing", commands: [
            CheatCommand(title: "Delete line", command: "dd", description: "Delete the current line and copy it to the clipboard (register)."),
            CheatCommand(title: "Delete word", command: "dw", description: "Delete from the cursor to the end of the current word."),
            CheatCommand(title: "Undo / redo", command: "u / Ctrl+r", description: "Undo the last action (u) or redo the last undone action (Ctrl+r)."),
            CheatCommand(title: "Copy line", command: "yy", description: "Yank (copy) the current line."),
            CheatCommand(title: "Paste", command: "p", description: "Paste the contents of the clipboard after the cursor."),
        ]),
        CheatCategory(name: "Search & replace", commands: [
            CheatCommand(title: "Search forward", command: "/pattern", description: "Search forward in the document for the specified pattern."),
            CheatCommand(title: "Search backward", command: "?pattern", description: "Search backward in the document for the specified pattern."),
            CheatCommand(title: "Next/prev match", command: "n / N", description: "Jump to the next (n) or previous (N) search match."),
            CheatCommand(title: "Global replace", command: ":%s/old/new/g", description: "Replace all occurrences of 'old' with 'new' throughout the entire file."),
        ]),
    ]),
    Cheatsheet(title: "SQL", categories: [
        CheatCategory(name: "Querying data", commands: [
            CheatCommand(title: "Select all", command: "SELECT * FROM table;", description: "Retrieve all columns and rows from a table."),
            CheatCommand(title: "Select distinct", command: "SELECT DISTINCT col FROM table;", description: "Retrieve unique values from a specific column."),
            CheatCommand(title: "Filter results", command: "SELECT * FROM table WHERE col = 'val';", description: "Filter rows based on a specific condition."),
            CheatCommand(title: "Sort results", command: "SELECT * FROM table ORDER BY col DESC;", description: "Sort the result set in descending order based on a column."),
        ]),
        CheatCategory(name: "Data modification", commands: [
            CheatCommand(title: "Insert row", command: "INSERT INTO table (col1, col2) VALUES (v1, v2);", description: "Add a new record into a table."),
            CheatCommand(title: "Update row", command: "UPDATE table SET col = new_val WHERE condition;", description: "Modify existing records in a table matching a condition."),
            CheatCommand(title: "Delete row", command: "DELETE FROM table WHERE condition;", description: "Remove records from a table matching a condition."),
        ]),
        CheatCategory(name: "Joins & aggregation", commands: [
            CheatCommand(title: "Inner join", command: "SELECT * FROM t1 INNER JOIN t2 ON t1.id = t2.id;", description: "Return rows that have matching values in both tables."),
            CheatCommand(title: "Left join", command: "SELECT * FROM t1 LEFT JOIN t2 ON t1.id = t2.id;", description: "Return all rows from the left table, and matched rows from the right."),
            CheatCommand(title: "Count rows", command: "SELECT COUNT(*) FROM table;", description: "Count the total number of rows in a table."),
            CheatCommand(title: "Group by", command: "SELECT col, COUNT(*) FROM table GROUP BY col;", description: "Group rows that have the same values into summary rows."),
        ]),
    ]),
    Cheatsheet(title: "ADB", categories: [
        CheatCategory(name: "Devices & connection", commands: [
            CheatCommand(title: "List devices", command: "adb devices", description: "List all connected physical devices and emulators."),
            CheatCommand(title: "Connect Wi-Fi", command: "adb connect <ip>:<port>", description: "Connect to an Android device over Wi-Fi TCP/IP."),
            CheatCommand(title: "Restart server", command: "adb kill-server && adb start-server", description: "Restart the ADB background daemon."),
        ]),
        CheatCategory(name: "App management", commands: [
            CheatCommand(title: "Install APK", command: "adb install app.apk", description: "Install an Android application package to the device."),
            CheatCommand(title: "Uninstall app", command: "adb uninstall com.package.name", description: "Uninstall an application using its package name."),
            CheatCommand(title: "Clear app data", command: "adb shell pm clear com.package.name", description: "Clear all data and cache for a specific application."),
        ]),
        CheatCategory(name: "Files & shell", commands: [
            CheatCommand(title: "Push file", command: "adb push local.txt /sdcard/", description: "Copy a file from your computer to the Android device."),
            CheatCommand(title: "Pull file", command: "adb pull /sdcard/file.txt .", description: "Copy a file from the Android device to your computer."),
            CheatCommand(title: "Open shell", command: "adb shell", description: "Open an interactive Linux command-line shell on the device."),
            CheatCommand(title: "View logs", command: "adb logcat", description: "View the system and application log output in real-time."),
        ]),
    ]),
    Cheatsheet(title: "npm / pip", categories: [
        CheatCategory(name: "npm", commands: [
            CheatCommand(title: "Install", command: "npm install", description: "Install the dependencies in package.json."),
            CheatCommand(title: "Clean install", command: "npm ci", description: "Install exactly what package-lock.json lists. Use it in CI."),
            CheatCommand(title: "Add package", command: "npm install <pkg>", description: "Add a runtime dependency."),
            CheatCommand(title: "Add dev package", command: "npm install -D <pkg>", description: "Add a development dependency."),
            CheatCommand(title: "Run script", command: "npm run <script>", description: "Run a script from package.json."),
            CheatCommand(title: "Outdated", command: "npm outdated", description: "List packages with newer versions."),
            CheatCommand(title: "Why installed", command: "npm ls <pkg>", description: "Show which packages depend on a package."),
            CheatCommand(title: "Run without install", command: "npx <command>", description: "Run a package's binary without installing it globally."),
            CheatCommand(title: "Fix advisories", command: "npm audit fix", description: "Upgrade packages with known vulnerabilities."),
        ]),
        CheatCategory(name: "pnpm", commands: [
            CheatCommand(title: "Install", command: "pnpm install", description: "Install the dependencies."),
            CheatCommand(title: "Add package", command: "pnpm add <pkg>", description: "Add a dependency. Use -D for a dev dependency."),
            CheatCommand(title: "Run script", command: "pnpm <script>", description: "Run a script from package.json."),
            CheatCommand(title: "Run without install", command: "pnpm dlx <command>", description: "Like npx: run a package once."),
        ]),
        CheatCategory(name: "pip", commands: [
            CheatCommand(title: "Create venv", command: "python -m venv .venv", description: "Create a virtual environment in .venv."),
            CheatCommand(title: "Activate venv", command: "source .venv/bin/activate", description: "Use the venv in this shell. On Windows: .venv\\Scripts\\activate"),
            CheatCommand(title: "Install package", command: "pip install <pkg>", description: "Install a package into the active environment."),
            CheatCommand(title: "Install from file", command: "pip install -r requirements.txt", description: "Install every package listed in a requirements file."),
            CheatCommand(title: "Freeze", command: "pip freeze > requirements.txt", description: "Write the installed versions to a requirements file."),
            CheatCommand(title: "Outdated", command: "pip list --outdated", description: "List packages with newer versions."),
            CheatCommand(title: "Package info", command: "pip show <pkg>", description: "Show version, location and dependencies of a package."),
        ]),
    ]),
    Cheatsheet(title: "PowerShell", categories: [
        CheatCategory(name: "Files", commands: [
            CheatCommand(title: "List files", command: "Get-ChildItem -Force", description: "List files, including hidden ones (alias ls, dir)."),
            CheatCommand(title: "Find files", command: "Get-ChildItem -Recurse -Filter *.log", description: "Search subfolders for matching file names."),
            CheatCommand(title: "Tail a file", command: "Get-Content <file> -Tail 50 -Wait", description: "Show the last 50 lines and follow new ones."),
            CheatCommand(title: "Search text", command: "Select-String -Path *.txt -Pattern \"<text>\"", description: "Find lines that match a pattern, like grep."),
            CheatCommand(title: "Copy folder", command: "Copy-Item <src> <dest> -Recurse", description: "Copy a folder and its contents."),
            CheatCommand(title: "Delete folder", command: "Remove-Item <path> -Recurse -Force", description: "Delete a folder and its contents. Use with caution."),
            CheatCommand(title: "New folder", command: "New-Item -ItemType Directory <dir>", description: "Create a folder."),
        ]),
        CheatCategory(name: "System", commands: [
            CheatCommand(title: "Top processes", command: "Get-Process | Sort-Object CPU -Descending | Select-Object -First 10", description: "Show the ten processes using the most CPU."),
            CheatCommand(title: "Stop process", command: "Stop-Process -Name <name>", description: "End processes by name."),
            CheatCommand(title: "Running services", command: "Get-Service | Where-Object Status -eq Running", description: "List running services."),
            CheatCommand(title: "Listening ports", command: "Get-NetTCPConnection -State Listen", description: "List TCP ports that accept connections."),
            CheatCommand(title: "Test a port", command: "Test-NetConnection <host> -Port <port>", description: "Check whether a host accepts connections on a port."),
            CheatCommand(title: "Show PATH", command: "$env:PATH -split ';'", description: "Print each PATH entry on its own line."),
            CheatCommand(title: "Where is a command", command: "Get-Command <name>", description: "Show where a command comes from, like which."),
            CheatCommand(title: "Examples", command: "Get-Help <cmdlet> -Examples", description: "Show usage examples for a cmdlet."),
        ]),
    ]),
]
