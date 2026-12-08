import os
import discord
from discord import app_commands
from ledger import Ledger

GUILD=int(os.environ["UDL_GUILD_ID"])
KNIGHT=int(os.environ["UDL_KNIGHT_ROLE_ID"])
db=Ledger(os.environ.get("UDL_DB_PATH","ledger.sqlite3"))
guild=discord.Object(id=GUILD)
class Client(discord.Client):
    async def setup_hook(self):
        await tree.sync(guild=guild)
client=Client(intents=discord.Intents.default())
tree=app_commands.CommandTree(client)
def authorized(i):
    return i.guild_id==GUILD and isinstance(i.user,discord.Member) and any(r.id==KNIGHT for r in i.user.roles)
async def reply(i,msg):
    await i.response.send_message(msg,ephemeral=True,allowed_mentions=discord.AllowedMentions.none())
@tree.command(name="quest_assign",description="Knight: stage an assignment",guild=guild)
async def assign(i:discord.Interaction,member:discord.Member,quest:str,objectives:str,favor:app_commands.Range[int,0,100]):
    if not authorized(i): return await reply(i,"Knight role required.")
    try:
        aid=db.assign(str(GUILD),str(i.user.id),str(member.id),quest,objectives,favor)
        await reply(i,f"Staged assignment {aid}. Alpha only; notify member privately.")
    except ValueError as e: await reply(i,str(e))
@tree.command(name="quest_submit",description="Submit an evidence reference",guild=guild)
async def submit(i:discord.Interaction,assignment:int,evidence:str):
    if i.guild_id!=GUILD: return await reply(i,"Wrong guild.")
    try:
        db.submit(str(GUILD),str(i.user.id),assignment,evidence)
        await reply(i,"Submitted for review. No Favor awarded.")
    except ValueError as e: await reply(i,str(e))
@tree.command(name="quest_review",description="Knight: request more proof or reject",guild=guild)
async def review(i:discord.Interaction,assignment:int,outcome:str,reason:str):
    if not authorized(i): return await reply(i,"Knight role required.")
    try:
        db.review(str(GUILD),str(i.user.id),assignment,outcome,reason)
        await reply(i,"Review recorded in staging ledger.")
    except ValueError as e: await reply(i,str(e))
@tree.command(name="favor_balance",description="Show staging balance",guild=guild)
async def balance(i:discord.Interaction):
    if i.guild_id!=GUILD: return await reply(i,"Wrong guild.")
    await reply(i,f"Staging balance: {db.balance(str(GUILD),str(i.user.id))}. Not official Favor.")
client.run(os.environ["DISCORD_TOKEN"])
