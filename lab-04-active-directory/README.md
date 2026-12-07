# Lab 04: Active Directory Domain Controller (Windows Server 2025, Server Core)

**Status:** Session 1 complete (7 Dec 2026) · **VM:** DC01, Windows Server 2025 Evaluation, Server Core · **Domain:** lab.local

Goal: build a working domain controller inside VirtualBox, then run it the way a company runs one: a server that owns a domain, with an organisational unit, a user account and a security group, all created from the command line on a machine that has no desktop at all.

Why this one matters: a domain controller is the machine that decides who can log on where. Almost every first-line support ticket (password reset, locked account, new starter, machine that cannot log in) ends up on one, so building and querying it is the most transferable thing in this lab series.

## Environment

| Item | Value |
|---|---|
| Host | Windows 11 laptop |
| Hypervisor | Oracle VirtualBox |
| Guest | Windows Server 2025 Evaluation (180-day evaluation ISO) |
| Install option | Server Core, no desktop |
| Server name | DC01 (DC01.lab.local) |
| Forest and domain | lab.local, new forest |
| Functional level | Windows Server 2025 |
| Admin account | Administrator |

## What I built, and why each piece matters

| Piece | What it is | Why it matters |
|---|---|---|
| VM `DC01` in VirtualBox | a pretend computer inside my laptop | the whole lab is disposable: snapshot it, break it, redo it |
| Server Core install | Windows Server without a desktop | fewer services running and less to patch; most production domain controllers are built this way |
| AD DS role | the Active Directory software | installing the role only adds the ability. Nothing is a domain yet |
| Promotion to a new forest `lab.local` | turning the server into the first domain controller | this is the step that creates the domain itself, and it restarts the machine |
| DNS on DC01 | the name service the domain depends on | clients find the domain by asking DNS. A domain controller registers itself there during promotion |
| OU `Staff` | a folder inside the domain | rules, permissions and delegation can be applied to a whole OU at once |
| User `john` | a domain account | one account that works on every machine joined to the domain |
| Group `StaffTeam` | a Global Security group | permissions are given to groups, never to people one by one |

## Step 1: Build the VM and install Windows Server 2025

1. Download the Windows Server 2025 evaluation ISO from Microsoft's Evaluation Center (180 days, free, no key).
2. In VirtualBox: **New**, name the machine `DC01`, type Microsoft Windows, and point it at the ISO.
3. Start the machine and press a key at the boot prompt.
4. At the edition list choose **Windows Server 2025 Standard Evaluation**, the option **without** Desktop Experience. That choice is what installs Server Core.
5. Install, set the Administrator password, and sign in.

Why Server Core: it is the same Windows Server, minus the desktop. Less software running means less to patch and fewer things to break, which is exactly what you want on the machine that holds every password in the domain.

## Step 2: Discover there is no Server Manager

At the prompt I typed `servermanager` to open the usual management window, and got "not recognized".

That is not a fault. Server Core has no desktop and no graphical tools. Everything I would normally click, I have to do in PowerShell.

Fix: forget the GUI and do the rest of the lab in PowerShell. Run `powershell` from the command prompt first if the prompt is the plain `cmd.exe` one.

## Step 3: Install the AD DS role

```powershell
Install-WindowsFeature AD-Domain-Services
```

That installs the software. The server is still not a domain controller; it only has the ability to become one.

I ran it without any switches on purpose. The version with `-IncludeManagementTools` kept failing because of the space problem below, and on Server Core I do not need the graphical tools anyway: the Active Directory PowerShell commands arrive with the role.

## Step 4: Promote the server, which creates the domain

Typing a cmdlet name with a hyphen is where my keyboard fights me (see "What went wrong"), so I let PowerShell finish the name:

1. Type `Install` and press **Tab** until the line reads `Install-ADDSForest`, then press **Enter**.
2. It asks for the domain name: `lab.local`.
3. It asks for a Directory Services Restore Mode password. That is the emergency password for repairing the directory; I wrote it down and kept it out of this repo.
4. It warns about DNS delegation. Answer `Y`.

The server installs DNS, creates the forest and restarts on its own.

Why a new forest: a forest is the top-level security boundary. Creating one makes this server the first and most important machine in the directory, and `.local` keeps the name private so it can never clash with a real website.

## Step 5: Check the domain exists

```powershell
Get-ADDomain
```

Output showed `lab.local` with the functional level at Windows Server 2025. That is a real, working domain.

## Step 6: Create the first OU

```powershell
New-ADOrganizationalUnit Staff
```

This one takes no switches at all, which is why it was the first command that went through cleanly.

Why an OU: it is a container. Later, when a rule or a permission applies to everybody in Staff, I change it in one place instead of on every account.

## Step 7: Create the first user

```powershell
New-ADUser  -Name "John ELHAMI"  -SamAccountName john  -Path "OU=Staff,DC=lab,DC=local"
net user john <lab password> /domain
Enable-ADAccount john
```

`New-ADUser` creates the account, `net user` sets the password, `Enable-ADAccount` switches it on (a new account is created disabled).

Why three commands: in Active Directory an account, its password and its enabled state are separate properties. Learning that early saves confusion later, because a disabled account looks exactly like a wrong password to the person trying to log in.

### The name came out wrong

`Get-ADUser john` showed the account's name as `-NameJohn ELHAMI`. The space before `-Name` had been eaten, so the parameter name was swallowed into the value and became part of the account name.

Renaming it needed the object's existing distinguished name, because `-Identity john` looks an object up by its name, and its name was the broken one:

```powershell
$dn=(Get-ADUser john).DistinguishedName
$nn="John ELHAMI"
Rename-ADObject $dn $nn
```

Three short lines, no switches to break. `Get-ADUser john` then showed `CN=John Elhami,OU=Staff,DC=lab,DC=local`, which is the name the object keeps: Active Directory tidied the capitalisation to John Elhami.

## Step 8: Create the group and put the user in it

```powershell
New-ADGroup StaffTeam
```

It then prompts for the two values it needs: `GroupScope:` type `Global`, `GroupCategory:` type `Security`.

```powershell
Add-ADGroupMember StaffTeam john
```

## Verify

```powershell
Get-ADUser john
Get-ADGroup StaffTeam
```

- `Get-ADUser john` shows `Enabled: True` and `DistinguishedName` inside `OU=Staff,DC=lab,DC=local`.
- `Get-ADGroup StaffTeam` shows a Global Security group, created under `CN=Users`.
- `Get-ADDomain` shows `lab.local`.

## What went wrong

**1. `servermanager` was not recognised.**
Server Core has no Server Manager, no desktop and no graphical tools. Every job I would normally click is a PowerShell cmdlet instead. That was the single biggest adjustment in this session.

**2. My keyboard drops the space before any `-word`.**
`New-ADUser -Name` kept arriving as `New-ADUser-Name`, so PowerShell saw one long word and rejected it. The role install was the first casualty: `Install-WindowsFeature AD-Domain-Services -IncludeManagementTools` arrived as one long feature name, and Windows answered that no such feature existed. What worked:

- Put **two spaces** before each switch. If one space gets eaten, the other survives.
- Type the first few letters and press **Tab** to let PowerShell complete cmdlet names.
- If a command has mandatory parameters, run it with no switches at all (`New-ADGroup StaffTeam`) and answer the prompts it asks. Fewer typed switches, fewer chances to mistype.

**3. The user's name came out as `-NameJohn ELHAMI`.**
The first `New-ADUser` lost the space before `-Name`, so the parameter name ended up inside the value and became part of the account name. `Rename-ADObject -Identity john` then failed with `ADIdentityNotFoundException`, because `-Identity` resolves an object by its name and `john` was not the name. The fix was to pass the object's existing distinguished name instead, captured first with `(Get-ADUser john).DistinguishedName`.

**4. `Add-ADGroupMember` said the group was not there.**
The earlier `New-ADGroup` had not finished; the next command was typed while PowerShell was still asking for `GroupScope`. Fixed by checking with `Get-ADGroup StaffTeam`, recreating the group, waiting for the prompt to come back, and then adding the member.

## What I learned

- A domain controller does not need a desktop. Server Core plus PowerShell is enough, and it is how the real thing is usually built.
- Installing the AD DS role and promoting the server are two separate steps. The first adds the ability, the second creates the domain.
- The domain controller is its own DNS server, and clients find the domain through DNS. If DNS is wrong later, logons fail even though the domain is fine.
- An OU is where rules land. A group is what grants access. Beginners put a user in a folder and expect access; that is not how it works.
- Tab completion and PowerShell's own prompts are the fastest way around a keyboard that fights you.

## Evidence

All three screenshots sit next to this file, in `lab-04-active-directory/`:

- `01-domain.png.jpeg`: `Get-ADDomain` for lab.local.
- `02-ou.png.jpeg`: `Get-ADOrganizationalUnit` for the Staff OU.
- `03-user-group-membership.jpeg`: `Get-ADUser john`, `Get-ADGroup StaffTeam` and `Get-ADGroupMember StaffTeam` on one screen.

## Next

Join a Windows 11 client to lab.local, and log on with the domain account instead of a local one.
