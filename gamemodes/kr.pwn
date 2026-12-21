
// ============================================
//  Kingdom Russia — гейммод v0.2
//  Файл: gamemodes/kr.pwn
// ============================================

#include <a_samp>

#define SERVER_NAME     "Kingdom Russia"
#define START_MONEY     15000

// ---------- РАБОТЫ ----------
#define JOB_NONE        0
#define JOB_MCHS        1
#define JOB_DALNOBOY    2
#define JOB_VODOLAZ     3
#define JOB_GAZOVSHIK   4
#define JOB_SVARSHIK    5

new JobNames[6][32] = {
    "Безработный",
    "Сотрудник МЧС",
    "Дальнобойщик",
    "Водолаз",
    "Газовщик",
    "Сварщик"
};

// ---------- ФРАКЦИИ ----------
#define FRAC_NONE       0
#define FRAC_PRESIDENT  1
#define FRAC_DEPUTY     2
#define FRAC_GIBDD      3
#define FRAC_FSB        4
#define FRAC_FSIN       5
#define FRAC_HOSPITAL   6
#define FRAC_MVD        7
#define FRAC_GOVERNMENT 8
#define FRAC_LICENSERS  9

new FracNames[10][32] = {
    "Гражданский",
    "Президент",
    "Депутат",
    "ГИБДД",
    "ФСБ",
    "ФСИН",
    "Больница",
    "МВД",
    "Правительство",
    "Лицензеры"
};

// ---------- АДМИНКА: 9 УРОВНЕЙ ----------
#define ADMIN_OWNER     9

new AdminNames[10][32] = {
    "Игрок",
    "Модератор",
    "Мл. администратор",
    "Администратор",
    "Ст. администратор",
    "Главный модератор",
    "Зам. главного администратора",
    "Главный администратор",
    "Технический администратор",
    "Владелец проекта"
};

// ---------- ДАННЫЕ ИГРОКА ----------
enum PlayerData {
    pRegistered,
    pLogged,
    pMoney,
    pJob,
    pFrac,
    pAdmin,     // уровень админки 0-9
    pMuted      // 1 = мут
};
new PInfo[MAX_PLAYERS][PlayerData];

#define SPAWN_X 1755.0
#define SPAWN_Y -1900.0
#define SPAWN_Z 13.5
#define SPAWN_ANGLE 270.0

// ============================================
//  ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ
// ============================================

// простой хеш пароля (вместо открытого текста)
GetPassHash(const pass[])
{
    new hash = 5381;
    for (new i = 0; i < strlen(pass); i++)
        hash = (hash * 33 + pass[i]) % 2147483647;
    return hash;
}

// разрезание команды на слова
strtok(const str[], &idx)
{
    new len = strlen(str);
    while ((idx < len) && (str[idx] <= ' ')) idx++;
    new start = idx;
    new result[64];
    while ((idx < len) && (str[idx] > ' ') && ((idx - start) < sizeof(result) - 1))
    {
        result[idx - start] = str[idx];
        idx++;
    }
    result[idx - start] = 0;
    return result;
}

GetAccPath(playerid)
{
    new name[MAX_PLAYER_NAME], path[64];
    GetPlayerName(playerid, name, sizeof(name));
    format(path, sizeof(path), "accounts/%s.ini", name);
    return path;
}

SavePlayer(playerid)
{
    if (!PInfo[playerid][pRegistered]) return 0;
    new path[64], str[96];
    path = GetAccPath(playerid);
    new File:f = fopen(path, io_write);
    if (!f) return 0;
    format(str, sizeof(str), "money=%d\n", PInfo[playerid][pMoney]);
    fwrite(f, str);
    format(str, sizeof(str), "job=%d\n", PInfo[playerid][pJob]);
    fwrite(f, str);
    format(str, sizeof(str), "frac=%d\n", PInfo[playerid][pFrac]);
    fwrite(f, str);
    format(str, sizeof(str), "admin=%d\n", PInfo[playerid][pAdmin]);
    fwrite(f, str);
    fclose(f);
    return 1;
}

LoadPlayer(playerid)
{
    new path[64], line[128], key[32], value[64];
    path = GetAccPath(playerid);
    new File:f = fopen(path, io_read);
    if (!f) return 0;
    while (fread(f, line))
    {
        new pos = strfind(line, "=");
        if (pos < 1) continue;
        strmid(key, line, 0, pos, sizeof(key));
        strmid(value, line, pos + 1, strlen(line) - 1, sizeof(value));
        if (strcmp(key, "money", true) == 0)       PInfo[playerid][pMoney] = strval(value);
        else if (strcmp(key, "job", true) == 0)    PInfo[playerid][pJob]   = strval(value);
        else if (strcmp(key, "frac", true) == 0)   PInfo[playerid][pFrac]  = strval(value);
        else if (strcmp(key, "admin", true) == 0)  PInfo[playerid][pAdmin] = strval(value);
    }
    fclose(f);
    return 1;
}

// проверка уровня админки
IsAdmin(playerid, minlvl)
{
    return (PInfo[playerid][pAdmin] >= minlvl);
}

// ============================================
//  ДИАЛОГИ (регистрация и вход)
// ============================================

#define DIALOG_REGISTER 1
#define DIALOG_LOGIN    2

public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    switch (dialogid)
    {
        case DIALOG_REGISTER:
        {
            if (!response) return Kick(playerid);
            if (strlen(inputtext) < 4)
            {
                SendClientMessage(playerid, 0xFF4444FF, "Пароль слишком короткий — минимум 4 символа.");
                ShowPlayerDialog(playerid, DIALOG_REGISTER, DIALOG_STYLE_PASSWORD,
                    "Регистрация "SERVER_NAME, "Введите пароль для нового аккаунта:", "Готово", "Выход");
                return 1;
            }
            new path[64], str[64];
            path = GetAccPath(playerid);
            new File:f = fopen(path, io_write);
            format(str, sizeof(str), "passhash=%d\n", GetPassHash(inputtext));
            fwrite(f, str);
            fclose(f);
            PInfo[playerid][pRegistered] = 1;
            PInfo[playerid][pLogged] = 1;
            PInfo[playerid][pMoney] = START_MONEY;
            PInfo[playerid][pJob] = JOB_NONE;
            PInfo[playerid][pFrac] = FRAC_NONE;
            PInfo[playerid][pAdmin] = 0;
            SavePlayer(playerid);
            SendClientMessage(playerid, 0x66FF66FF, "Добро пожаловать в "SERVER_NAME"! Аккаунт создан.");
            return 1;
        }
        case DIALOG_LOGIN:
        {
            if (!response) return Kick(playerid);
            new path[64], line[128], str[64];
            path = GetAccPath(playerid);
            new File:f = fopen(path, io_read);
            new stored = -1, found = 0;
            if (f)
            {
                while (fread(f, line))
                {
                    if (strfind(line, "passhash=") == 0)
                    {
                        new pos = strfind(line, "=");
                        strmid(str, line, pos + 1, strlen(line) - 1, sizeof(str));
                        stored = strval(str);
                        break;
                    }
                }
                fclose(f);
            }
            if (stored == GetPassHash(inputtext)) found = 1;
            if (!found)
            {
                SendClientMessage(playerid, 0xFF4444FF, "Неверный пароль. Попробуйте снова.");
                ShowPlayerDialog(playerid, DIALOG_LOGIN, DIALOG_STYLE_PASSWORD,
                    "Вход "SERVER_NAME, "Введите пароль:", "Вход", "Выход");
                return 1;
            }
            LoadPlayer(playerid);
            PInfo[playerid][pLogged] = 1;
            GivePlayerMoney(playerid, PInfo[playerid][pMoney] - GetPlayerMoney(playerid));
            SendClientMessage(playerid, 0x66FF66FF, "С возвращением в "SERVER_NAME"!");
            return 1;
        }
    }
    return 0;
}

// ============================================
//  ОСНОВНЫЕ СОБЫТИЯ
// ============================================

public OnGameModeInit()
{
    SetGameModeText("Kingdom Russia RP");
    AddPlayerClass(0, SPAWN_X, SPAWN_Y, SPAWN_Z, SPAWN_ANGLE, 0, 0, 0, 0, 0, 0);
    return 1;
}

public OnPlayerConnect(playerid)
{
    PInfo[playerid][pRegistered] = 0;
    PInfo[playerid][pLogged] = 0;
    PInfo[playerid][pMoney] = 0;
    PInfo[playerid][pJob] = JOB_NONE;
    PInfo[playerid][pFrac] = FRAC_NONE;
    PInfo[playerid][pAdmin] = 0;
    PInfo[playerid][pMuted] = 0;

    new name[MAX_PLAYER_NAME], msg[128];
    GetPlayerName(playerid, name, sizeof(name));
    format(msg, sizeof(msg), "%s заходит на сервер "SERVER_NAME"!", name);
    SendClientMessageToAll(0x88AAFFFF, msg);

    new path[64];
    path = GetAccPath(playerid);
    new File:f = fopen(path, io_read);
    if (f)
    {
        fclose(f);
        ShowPlayerDialog(playerid, DIALOG_LOGIN, DIALOG_STYLE_PASSWORD,
            "Вход "SERVER_NAME, "Введите пароль от аккаунта:", "Вход", "Выход");
    }
    else
    {
        ShowPlayerDialog(playerid, DIALOG_REGISTER, DIALOG_STYLE_PASSWORD,
            "Регистрация "SERVER_NAME, "Введите пароль для нового аккаунта:", "Готово", "Выход");
    }
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    SavePlayer(playerid);
    return 1;
}

public OnPlayerSpawn(playerid)
{
    SetPlayerSkin(playerid, 2);
    GivePlayerMoney(playerid, PInfo[playerid][pMoney] - GetPlayerMoney(playerid));
    return 1;
}

public OnPlayerText(playerid, text[])
{
    if (PInfo[playerid][pMuted])
    {
        SendClientMessage(playerid, 0xFF4444FF, "Вам выдан мут — чат недоступен.");
        return 0;
    }
    return 1;
}

// ============================================
//  КОМАНДЫ
// ============================================

public OnPlayerCommandText(playerid, cmdtext[])
{
    new idx = 0, tmp[64], tmp2[64], id, msg[144], name[MAX_PLAYER_NAME], name2[MAX_PLAYER_NAME];

    // ---------- ИГРОКАМ ----------
    if (strcmp("/help", cmdtext, true) == 0)
    {
        SendClientMessage(playerid, 0xFFFFFFFF, "--- "SERVER_NAME" — команды ---");
        SendClientMessage(playerid, 0xFFFFFFFF, "/me — информация о персонаже");
        SendClientMessage(playerid, 0xFFFFFFFF, "/jobs — список работ");
        SendClientMessage(playerid, 0xFFFFFFFF, "/factions — список фракций");
        return 1;
    }
    if (strcmp("/me", cmdtext, true) == 0)
    {
        format(msg, sizeof(msg), "Работа: %s | Фракция: %s | Админ: %s (lvl %d)",
            JobNames[PInfo[playerid][pJob]],
            FracNames[PInfo[playerid][pFrac]],
            AdminNames[PInfo[playerid][pAdmin]],
            PInfo[playerid][pAdmin]);
        SendClientMessage(playerid, 0xFFFFFFFF, msg);
        return 1;
    }
    if (strcmp("/jobs", cmdtext, true) == 0)
    {
        SendClientMessage(playerid, 0xFFFFFFFF, "Работы на сервере:");
        for (new i = 1; i < sizeof(JobNames); i++)
        {
            format(msg, sizeof(msg), "%d. %s", i, JobNames[i]);
            SendClientMessage(playerid, 0xFFFFFFFF, msg);
        }
        return 1;
    }
    if (strcmp("/factions", cmdtext, true) == 0)
    {
        SendClientMessage(playerid, 0xFFFFFFFF, "Фракции на сервере:");
        for (new i = 1; i < sizeof(FracNames); i++)
        {
            format(msg, sizeof(msg), "%d. %s", i, FracNames[i]);
            SendClientMessage(playerid, 0xFFFFFFFF, msg);
        }
        return 1;
    }

    // ---------- АДМИНКА ----------
    if (strcmp("/a", cmdtext, true, 3) == 0)
    {
        if (!IsAdmin(playerid, 1)) return SendClientMessage(playerid, 0xFF4444FF, "Вы не администратор.");
        idx = 3;
        tmp = strtok(cmdtext, idx);
        if (!strlen(tmp)) return SendClientMessage(playerid, 0xFFFF99FF, "/a [текст]");
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "[A] %s (%s): %s", name, AdminNames[PInfo[playerid][pAdmin]], cmdtext[3]);
        for (new i = 0; i < MAX_PLAYERS; i++)
            if (IsPlayerConnected(i) && IsAdmin(i, 1))
                SendClientMessage(i, 0x66CCFFFF, msg);
        return 1;
    }
    if (strcmp("/admins", cmdtext, true) == 0)
    {
        SendClientMessage(playerid, 0xFFFFFFFF, "Администрация онлайн:");
        for (new i = 0; i < MAX_PLAYERS; i++)
        {
            if (IsPlayerConnected(i) && IsAdmin(i, 1))
            {
                GetPlayerName(i, name, sizeof(name));
                format(msg, sizeof(msg), "%s — %s (lvl %d)", name, AdminNames[PInfo[i][pAdmin]], PInfo[i][pAdmin]);
                SendClientMessage(playerid, 0xFFFFFFFF, msg);
            }
        }
        return 1;
    }
    if (strcmp("/goto", cmdtext, true, 6) == 0)
    {
        if (!IsAdmin(playerid, 1)) return SendClientMessage(playerid, 0xFF4444FF, "Вы не администратор.");
        idx = 6;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        new Float:x, Float:y, Float:z;
        GetPlayerPos(id, x, y, z);
        SetPlayerPos(playerid, x + 1.0, y, z);
        return 1;
    }
    if (strcmp("/kick", cmdtext, true, 6) == 0)
    {
        if (!IsAdmin(playerid, 2)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 2.");
        idx = 6;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        GetPlayerName(id, name, sizeof(name));
        GetPlayerName(playerid, name2, sizeof(name2));
        format(msg, sizeof(msg), "Администратор %s кикнул %s. Причина: %s", name2, name, cmdtext + idx);
        SendClientMessageToAll(0xFF8844FF, msg);
        Kick(id);
        return 1;
    }
    if (strcmp("/mute", cmdtext, true, 6) == 0)
    {
        if (!IsAdmin(playerid, 2)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 2.");
        idx = 6;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        PInfo[id][pMuted] = 1;
        GetPlayerName(id, name, sizeof(name));
        GetPlayerName(playerid, name2, sizeof(name2));
        format(msg, sizeof(msg), "Администратор %s выдал мут игроку %s.", name2, name);
        SendClientMessageToAll(0xFF8844FF, msg);
        return 1;
    }
    if (strcmp("/unmute", cmdtext, true, 8) == 0)
    {
        if (!IsAdmin(playerid, 2)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 2.");
        idx = 8;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        PInfo[id][pMuted] = 0;
        GetPlayerName(id, name, sizeof(name));
        format(msg, sizeof(msg), "Мут снят с игрока %s.", name);
        SendClientMessageToAll(0xFF8844FF, msg);
        return 1;
    }
    if (strcmp("/ban", cmdtext, true, 5) == 0)
    {
        if (!IsAdmin(playerid, 3)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 3.");
        idx = 5;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        GetPlayerName(id, name, sizeof(name));
        GetPlayerName(playerid, name2, sizeof(name2));
        new path[64], str[128];
        format(path, sizeof(path), "bans/%s.ini", name);
        new File:f = fopen(path, io_write);
        format(str, sizeof(str), "by=%s\nreason=%s\n", name2, cmdtext + idx);
        fwrite(f, str);
        fclose(f);
        format(msg, sizeof(msg), "Администратор %s забанил %s. Причина: %s", name2, name, cmdtext + idx);
        SendClientMessageToAll(0xFF4444FF, msg);
        Ban(id);
        return 1;
    }
    if (strcmp("/unban", cmdtext, true, 7) == 0)
    {
        if (!IsAdmin(playerid, 5)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 5.");
        idx = 7;
        tmp = strtok(cmdtext, idx);
        if (!strlen(tmp)) return SendClientMessage(playerid, 0xFFFF99FF, "/unban [ник]");
        new path[64];
        format(path, sizeof(path), "bans/%s.ini", tmp);
        fremove(path);
        format(msg, sizeof(msg), "Игрок %s разбанен.", tmp);
        SendClientMessage(playerid, 0x66FF66FF, msg);
        return 1;
    }
    if (strcmp("/setjob", cmdtext, true, 8) == 0)
    {
        if (!IsAdmin(playerid, 6)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 6.");
        idx = 8;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        tmp2 = strtok(cmdtext, idx);
        new job = strval(tmp2);
        if (!IsPlayerConnected(id) || job < 0 || job >= sizeof(JobNames))
            return SendClientMessage(playerid, 0xFFFF99FF, "/setjob [id] [работа 0-5]");
        PInfo[id][pJob] = job;
        GetPlayerName(id, name, sizeof(name));
        format(msg, sizeof(msg), "Вам выдана работа: %s", JobNames[job]);
        SendClientMessage(id, 0x66FF66FF, msg);
        return 1;
    }
    if (strcmp("/setfrac", cmdtext, true, 9) == 0)
    {
        if (!IsAdmin(playerid, 6)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 6.");
        idx = 9;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        tmp2 = strtok(cmdtext, idx);
        new frac = strval(tmp2);
        if (!IsPlayerConnected(id) || frac < 0 || frac >= sizeof(FracNames))
            return SendClientMessage(playerid, 0xFFFF99FF, "/setfrac [id] [фракция 0-9]");
        PInfo[id][pFrac] = frac;
        GetPlayerName(id, name, sizeof(name));
        format(msg, sizeof(msg), "Вас приняли во фракцию: %s", FracNames[frac]);
        SendClientMessage(id, 0x66FF66FF, msg);
        return 1;
    }
    if (strcmp("/givemoney", cmdtext, true, 11) == 0)
    {
        if (!IsAdmin(playerid, 7)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 7.");
        idx = 11;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        tmp2 = strtok(cmdtext, idx);
        new amount = strval(tmp2);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFFFF99FF, "Игрок не найден.");
        PInfo[id][pMoney] += amount;
        GivePlayerMoney(id, amount);
        return 1;
    }
    if (strcmp("/gethere", cmdtext, true, 9) == 0)
    {
        if (!IsAdmin(playerid, 8)) return SendClientMessage(playerid, 0xFF4444FF, "Требуется уровень 8.");
        idx = 9;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        if (!IsPlayerConnected(id)) return SendClientMessage(playerid, 0xFF4444FF, "Игрок не найден.");
        new Float:x, Float:y, Float:z;
        GetPlayerPos(playerid, x, y, z);
        SetPlayerPos(id, x + 1.0, y, z);
        return 1;
    }
    if (strcmp("/setadmin", cmdtext, true, 10) == 0)
    {
        if (!IsAdmin(playerid, ADMIN_OWNER)) return SendClientMessage(playerid, 0xFF4444FF, "Только Владелец проекта.");
        idx = 10;
        tmp = strtok(cmdtext, idx);
        id = strval(tmp);
        tmp2 = strtok(cmdtext, idx);
        new lvl = strval(tmp2);
        if (!IsPlayerConnected(id) || lvl < 0 || lvl > ADMIN_OWNER)
            return SendClientMessage(playerid, 0xFFFF99FF, "/setadmin [id] [уровень 0-9]");
        PInfo[id][pAdmin] = lvl;
        GetPlayerName(id, name, sizeof(name));
        GetPlayerName(playerid, name2, sizeof(name2));
        format(msg, sizeof(msg), "Владелец %s назначил %s администратором: %s (lvl %d)", name2, name, AdminNames[lvl], lvl);
        SendClientMessageToAll(0xFFD700FF, msg);
        return 1;
    }
    return 0;
}
