{
  OpenDesktopLink - open the URL from a .desktop link file in the browser.
  Copyright (C) 2026  Mark Wood https://www.geekspace.org
  SPDX-License-Identifier: GPL-3.0-or-later

  This program is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.

  This program is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License
  along with this program.  If not, see <https://www.gnu.org/licenses/>.
}

program OpenDesktopLink;

{$mode objfpc}{$H+}

uses
  SysUtils, IniFiles, Process;

const
  EX_USAGE = 64;  { sysexits.h: command line usage error }

var
  DesktopFile: string;
  Ini: TIniFile;
  URL: string;
  CmdOutput: string;

procedure ShowHelp;
begin
  Writeln('Usage: OpenDesktopLink <path-to-file.desktop>');
  Writeln('Opens the URL from a .desktop link file in the default web browser.');
  Writeln;
  Writeln('Options:');
  Writeln('  -h, --help    Show this help and exit.');
  Writeln;
  Writeln('Exit codes:');
  Writeln('  0   success');
  Writeln('  1   file not found');
  Writeln('  2   no URL in the .desktop file');
  Writeln('  3   xdg-open failed');
  Writeln('  4   unexpected error');
  Writeln('  ', EX_USAGE, '  usage error (no/invalid arguments)');
end;

{ Resolve xdg-open to an absolute path via PATH, falling back to
  /usr/bin/xdg-open if it is not found. SysUtils-only, no BaseUnix. }
function FindXdgOpen: string;
const
  Fallback = '/usr/bin/xdg-open';
begin
  Result := FileSearch('xdg-open', GetEnvironmentVariable('PATH'), False);
  if Result = '' then
    Result := Fallback;
end;

function OpenURL(const AURL: string; out AOutput: string): Boolean;
begin
  Result := RunCommand(FindXdgOpen, [AURL], AOutput);
end;

begin
  if ParamCount = 0 then
  begin
    Writeln(StdErr, 'Error: no .desktop file specified.');
    Writeln(StdErr, 'Try ''OpenDesktopLink --help'' for usage.');
    ExitCode := EX_USAGE;
    Exit;
  end;

  if (ParamStr(1) = '-h') or (ParamStr(1) = '--help') then
  begin
    ShowHelp;
    Exit;  { ExitCode stays 0 — help was explicitly requested }
  end;

  DesktopFile := ParamStr(1);

  if not FileExists(DesktopFile) then
  begin
    Writeln(StdErr, 'Error: File not found: ', DesktopFile);
    ExitCode := 1;
    Exit;
  end;

  try
    Ini := TIniFile.Create(DesktopFile);
    try
      URL := Ini.ReadString('Desktop Entry', 'URL', '');

      if URL = '' then
      begin
        Writeln(StdErr, 'Error: No URL found in the .desktop file.');
        ExitCode := 2;
        Exit;
      end;

      Writeln('Opening: ', URL);

      if not OpenURL(URL, CmdOutput) then
      begin
        Writeln(StdErr, 'Error: Failed to open URL with xdg-open');
        CmdOutput := TrimRight(CmdOutput);
        if CmdOutput <> '' then
          Writeln(StdErr, 'xdg-open output: ', CmdOutput);
        ExitCode := 3;
      end
      else
        Writeln('URL opened successfully.');

    finally
      Ini.Free;
    end;

  except
    on E: Exception do
    begin
      Writeln(StdErr, 'Error: ', E.Message);
      ExitCode := 4;
    end;
  end;
end.
