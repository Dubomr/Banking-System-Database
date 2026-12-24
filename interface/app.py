import tkinter as tk
from tkinter import ttk
import pyodbc
import database as db

BLUE = "#1f3a5f"
LIGHT = "#f4f6f9"
WIDTHS = {"IBAN": 230, "ChangedAt": 170, "AuditID": 70}


def error_text(error):
    return str(error.args[-1]).split("[SQL Server]", 1)[-1].split(" (SQL")[0]


def number(text):
    return int(text) if text.strip() else None


class Table(ttk.Frame):
    def __init__(self, parent, title, height=3):
        super().__init__(parent)
        ttk.Label(self, text=title, style="Title.TLabel").pack(anchor="w")
        self.tree = ttk.Treeview(self, show="headings", height=height)
        scroll = ttk.Scrollbar(self, command=self.tree.yview)
        self.tree.configure(yscrollcommand=scroll.set)
        scroll.pack(side="right", fill="y")
        self.tree.pack(fill="both", expand=True)

    def show(self, result):
        columns, rows = result
        self.tree.delete(*self.tree.get_children())
        self.tree["columns"] = columns
        for column in columns:
            self.tree.heading(column, text=column, anchor="w")
            self.tree.column(column, width=WIDTHS.get(column, 125), anchor="w")
        for row in rows:
            self.tree.insert("", "end", values=["" if v is None else str(v) for v in row])

    def clear(self):
        self.tree.delete(*self.tree.get_children())


class App(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("Banking System")
        self.geometry("1130x620")
        self.configure(bg=LIGHT)

        style = ttk.Style()
        style.theme_use("clam")
        style.configure(".", font=("Segoe UI", 10), background=LIGHT)
        style.configure("TNotebook.Tab", padding=(14, 6), background="#dde4ec")
        style.map("TNotebook.Tab", background=[("selected", "white")], foreground=[("selected", BLUE)])
        style.configure("Title.TLabel", font=("Segoe UI", 11, "bold"), foreground=BLUE)
        style.map("TCombobox", fieldbackground=[("readonly", "white")])
        style.configure("Treeview", rowheight=24)
        style.configure("Treeview.Heading", font=("Segoe UI", 10, "bold"), background="#dde4ec")
        style.configure("TButton", padding=6, background=BLUE, foreground="white")
        style.map("TButton", background=[("active", "#2f5488")])

        tk.Label(self, text="Banking System", bg=BLUE, fg="white",
                 font=("Segoe UI", 16, "bold"), pady=10).pack(fill="x")

        self.message = tk.Label(self, text="Ready", anchor="w", justify="left",
                                wraplength=1050, padx=10, pady=8, bg="#dde4ec")
        self.message.pack(side="bottom", fill="x")

        self.tabs = ttk.Notebook(self)
        self.tabs.pack(fill="both", expand=True, padx=10, pady=10)
        self.transaction_tab()
        self.account_tab()
        self.customer_tab()
        self.open_account_tab()
        self.query_tab()
        self.audit_tab()

    def new_tab(self, title):
        tab = ttk.Frame(self.tabs, padding=12)
        self.tabs.add(tab, text=title)
        form = ttk.Frame(tab)
        form.pack(fill="x", pady=(0, 10))
        return tab, form

    def add_field(self, form, label, value="", choices=None, width=13):
        box = ttk.Frame(form)
        box.pack(side="left", padx=(0, 12))
        ttk.Label(box, text=label).pack(anchor="w")
        if choices:
            field = ttk.Combobox(box, values=choices, state="readonly", width=13)
            field.set(choices[0])
        else:
            field = ttk.Entry(box, width=width)
            field.insert(0, value)
        field.pack()
        return field

    def show_message(self, text, ok=True):
        self.message.config(text=text, fg="white", bg="#2e7d4f" if ok else "#b3392f")

    def run(self, action):
        try:
            action()
        except ValueError:
            self.show_message("Please enter a valid number.", ok=False)
        except pyodbc.Error as error:
            self.show_message(error_text(error), ok=False)

    def transaction_tab(self):
        tab, form = self.new_tab("New Transaction")
        kind = self.add_field(form, "Type", choices=["Deposit", "Withdrawal", "Transfer", "CardPurchase"])
        amount = self.add_field(form, "Amount", "500")
        channel = self.add_field(form, "Channel", choices=["ATM", "Branch", "Online", "Mobile", "POS"])
        from_acc = self.add_field(form, "From account")
        to_acc = self.add_field(form, "To account", "1")
        employee = self.add_field(form, "Employee ID")
        card = self.add_field(form, "Card ID")
        before = Table(tab, "Account before")
        after = Table(tab, "Account after")

        def save():
            source, target = number(from_acc.get()), number(to_acc.get())
            card_id = number(card.get())
            if kind.get() == "CardPurchase" and card_id:
                source = db.get_card_account(card_id)
            after.clear()
            before.show(db.get_accounts(source, target))
            try:
                db.add_transaction(kind.get(), float(amount.get()), channel.get(),
                                   source, target, number(employee.get()), card_id)
                self.show_message("Transaction saved. The trigger updated the balance.")
            finally:
                after.show(db.get_accounts(source, target))

        ttk.Button(form, text="Save", command=lambda: self.run(save)).pack(side="left", anchor="s")
        before.pack(fill="x", pady=5)
        after.pack(fill="x", pady=5)

    def account_tab(self):
        tab, form = self.new_tab("Account Status")
        account = self.add_field(form, "Account ID", "3")
        status = self.add_field(form, "New status", choices=["Frozen", "Active", "Closed"])
        before = Table(tab, "Account before")
        after = Table(tab, "Account after")

        def update():
            account_id = number(account.get())
            after.clear()
            before.show(db.get_accounts(account_id))
            try:
                db.update_account_status(account_id, status.get())
                self.show_message("Account updated. The change is in the audit log.")
            finally:
                after.show(db.get_accounts(account_id))

        ttk.Button(form, text="Update", command=lambda: self.run(update)).pack(side="left", anchor="s")
        before.pack(fill="x", pady=5)
        after.pack(fill="x", pady=5)

    def customer_tab(self):
        tab, form = self.new_tab("Delete Customer")
        customer = self.add_field(form, "Customer ID", "106")
        before = Table(tab, "Customer before")
        after = Table(tab, "Customer after")

        def delete():
            customer_id = number(customer.get())
            after.clear()
            before.show(db.get_customer(customer_id))
            try:
                db.delete_customer(customer_id)
                self.show_message("Delete sent. The trigger marked the customer as Inactive.")
            finally:
                after.show(db.get_customer(customer_id))

        ttk.Button(form, text="Delete", command=lambda: self.run(delete)).pack(side="left", anchor="s")
        before.pack(fill="x", pady=5)
        after.pack(fill="x", pady=5)

    def open_account_tab(self):
        tab, form = self.new_tab("Open Account")
        customer = self.add_field(form, "Customer ID", "3")
        iban = self.add_field(form, "IBAN", "TR990006100000000000010001", width=28)
        currency = self.add_field(form, "Currency", choices=["TRY", "USD", "EUR"])
        account_type = self.add_field(form, "Account type ID", "1")
        branch = self.add_field(form, "Branch ID", "1")
        before = Table(tab, "Accounts of the customer before")
        after = Table(tab, "Accounts of the customer after")

        def open_account():
            customer_id = number(customer.get())
            after.clear()
            before.show(db.get_customer_accounts(customer_id))
            try:
                db.open_account(customer_id, iban.get(), currency.get(),
                                number(account_type.get()), number(branch.get()))
                self.show_message("Account opened with its primary holder.")
            finally:
                after.show(db.get_customer_accounts(customer_id))

        ttk.Button(form, text="Open", command=lambda: self.run(open_account)).pack(side="left", anchor="s")
        before.pack(fill="x", pady=5)
        after.pack(fill="x", pady=5)

    def query_tab(self):
        tab, form = self.new_tab("Queries")
        chosen = ttk.Combobox(form, values=list(db.QUERIES), state="readonly", width=32)
        chosen.current(0)
        chosen.pack(side="left", anchor="s", padx=(0, 12))
        fields_frame = ttk.Frame(form)
        fields_frame.pack(side="left")
        table = Table(tab, "Result", height=16)
        fields = []

        def show_fields(event=None):
            for child in fields_frame.winfo_children():
                child.destroy()
            fields.clear()
            for label, example in db.QUERIES[chosen.get()][1]:
                fields.append(self.add_field(fields_frame, label, example))
            if not fields:
                ttk.Frame(fields_frame, width=1, height=1).pack()

        def run_query():
            result = db.run_query(chosen.get(), [f.get() for f in fields])
            table.show(result)
            self.show_message(f"{len(result[1])} rows")

        chosen.bind("<<ComboboxSelected>>", show_fields)
        show_fields()
        ttk.Button(form, text="Run", command=lambda: self.run(run_query)).pack(side="left", anchor="s")
        table.pack(fill="both", expand=True)

    def audit_tab(self):
        tab, form = self.new_tab("Audit Log")
        table = Table(tab, "Audit log (newest first)", height=16)

        def refresh():
            table.show(db.get_audit_log())

        def daily_update():
            db.daily_update()
            refresh()
            self.show_message("Daily update finished: expired cards and overdue installments are marked.")

        ttk.Button(form, text="Refresh", command=lambda: self.run(refresh)).pack(side="left")
        ttk.Button(form, text="Run daily update", command=lambda: self.run(daily_update)).pack(side="left", padx=10)
        table.pack(fill="both", expand=True)

        def tab_changed(event):
            self.message.config(text="Ready", fg="black", bg="#dde4ec")
            if self.tabs.index("current") == 5:
                self.run(refresh)

        self.tabs.bind("<<NotebookTabChanged>>", tab_changed)


if __name__ == "__main__":
    App().mainloop()
