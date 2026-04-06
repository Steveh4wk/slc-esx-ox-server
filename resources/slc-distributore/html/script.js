const overlay = document.getElementById('overlay');
const buyerUI = document.getElementById('buyer-ui');
const vendorUI = document.getElementById('vendor-ui');
const machineName = document.getElementById('machine-name');
const vendorMachineName = document.getElementById('vendor-machine-name');
const itemsGrid = document.getElementById('items-grid');
const vendorInventorySummary = document.getElementById('vendor-inventory-summary');
const vendorInventoryList = document.getElementById('vendor-inventory-list');
const vendorStockSummary = document.getElementById('vendor-stock-summary');
const vendorStockList = document.getElementById('vendor-stock-list');
const pinInput = document.getElementById('pin-input');
const confirmPin = document.getElementById('confirm-pin');
const vendorBalance = document.getElementById('vendor-balance');
const withdrawBalance = document.getElementById('withdraw-balance');
const openBuyerMode = document.getElementById('open-buyer-mode');
const returnVendor = document.getElementById('return-vendor');
const closeMachine = document.getElementById('close-machine');
const pinClear = document.getElementById('pin-clear');
const pinBackspace = document.getElementById('pin-backspace');
const pinClearBottom = document.getElementById('pin-clear-bottom');
const vendorAuthShell = document.getElementById('vendor-auth-shell');
const vendorEditorToolbar = document.getElementById('vendor-editor-toolbar');
const vendorEditorBody = document.getElementById('vendor-editor-body');
const toast = document.getElementById('toast');

let machines = {};
let currentMachineId = null;
let vendorInventory = [];
let vendorAccessUnlocked = false;

function resourcePost(endpoint, data = {}) {
    return fetch(`https://${GetParentResourceName()}/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data)
    }).then((response) => response.json());
}

function money(value) {
    return `$${Number(value || 0)}`;
}

function esc(text) {
    const div = document.createElement('div');
    div.innerText = text == null ? '' : String(text);
    return div.innerHTML;
}

function getMachineItems(machine) {
    if (!machine || !machine.items) return [];
    if (Array.isArray(machine.items)) return machine.items;

    return Object.keys(machine.items)
        .sort((a, b) => Number(a) - Number(b))
        .map((key) => machine.items[key]);
}

function hasStock(item) {
    return !!(item && item.name && Number(item.quantity) > 0);
}

function itemDescription(item, fallback = 'Descrizione non disponibile.') {
    const description = String((item && item.description) || '').trim();
    return description || fallback;
}

function imageMarkup(item, mode = 'product') {
    const artClass = mode === 'preview' ? 'preview-art' : 'product-art';
    const fallbackIcon = mode === 'preview' ? '+' : '?';

    if (item && item.image) {
        return `
            <div class="${artClass}">
                <img
                    data-vending-image="true"
                    src="${esc(item.image)}"
                    alt="${esc(item.label || item.name || 'Item')}"
                    data-fallback="${fallbackIcon}"
                >
            </div>
        `;
    }

    return `
        <div class="${artClass}">
            <div class="placeholder-icon">${fallbackIcon}</div>
        </div>
    `;
}

function hydrateImages(root = document) {
    root.querySelectorAll('img[data-vending-image="true"]').forEach((img) => {
        if (img.dataset.bound === 'true') return;

        img.dataset.bound = 'true';
        img.addEventListener('error', () => {
            const parent = img.parentElement;
            if (!parent) return;
            parent.innerHTML = `<div class="placeholder-icon">${esc(img.dataset.fallback || '?')}</div>`;
        }, { once: true });
    });
}

function clampNumber(value, min = 0, max = Infinity, fallback = min) {
    const parsed = Number(value);
    if (!Number.isFinite(parsed)) return fallback;
    return Math.max(min, Math.min(max, parsed));
}

function currentMachine() {
    return machines[currentMachineId] || null;
}

function setVendorState(machine, inventory) {
    if (machine && machine.id != null) {
        machines[machine.id] = machine;
        currentMachineId = machine.id;
    }

    vendorInventory = Array.isArray(inventory) ? inventory : vendorInventory;
}

function getInventoryEntry(name) {
    return vendorInventory.find((item) => item.name === name) || null;
}

function buildInventoryOptions(selectedName = '') {
    if (!vendorInventory.length) {
        return '<option value="">Nessun oggetto stackabile disponibile</option>';
    }

    return vendorInventory.map((item) => `
        <option value="${esc(item.name)}" ${item.name === selectedName ? 'selected' : ''}>
            ${esc(item.label)} (${Number(item.count)})
        </option>
    `).join('');
}

function hidePanels() {
    overlay.classList.add('hidden');
    buyerUI.classList.add('hidden');
    vendorUI.classList.add('hidden');
    returnVendor.classList.add('hidden');
}

function activatePanel(panel) {
    overlay.classList.remove('hidden');
    buyerUI.classList.add('hidden');
    vendorUI.classList.add('hidden');
    panel.classList.remove('hidden');
}

function showToast(message, type = 'success') {
    toast.textContent = message;
    toast.className = `toast ${type}`;
    toast.classList.remove('hidden');
    clearTimeout(showToast.timer);
    showToast.timer = setTimeout(() => toast.classList.add('hidden'), 2600);
}

function buyerCardMarkup(item, slotNum) {
    if (!hasStock(item)) {
        return `
            <article class="product-card empty">
                <div class="product-topline">
                    <span class="slot-chip">Slot ${slotNum}</span>
                    <span class="stock-pill">Vuoto</span>
                </div>

                <div class="product-window">
                    ${imageMarkup(null)}
                </div>

                <h3 class="product-name">Ripiano libero</h3>
                <p class="product-desc">Questo vano della vetrina e vuoto. Quando verra rifornito mostrera prodotto, etichetta prezzo e disponibilita come un vero distributore.</p>

                <div class="meta-row">
                    <div class="price-box">
                        <span>Prezzo</span>
                        <strong>--</strong>
                    </div>
                    <span class="code-pill">Nessun item</span>
                </div>
            </article>
        `;
    }

    const quantity = Number(item.quantity);
    const stockClass = quantity <= 5 ? 'stock-pill low' : 'stock-pill';

    return `
        <article class="product-card">
            <div class="product-topline">
                <span class="slot-chip">Slot ${slotNum}</span>
                <span class="${stockClass}">${quantity} disponibili</span>
            </div>

            <div class="product-window">
                ${imageMarkup(item)}
            </div>

            <h3 class="product-name">${esc(item.label || item.name)}</h3>
            <p class="product-desc">${esc(itemDescription(item))}</p>

            <div class="meta-row">
                <div class="price-box">
                    <span>Prezzo</span>
                    <strong>${money(item.price)}</strong>
                </div>
                <span class="code-pill">${esc(item.name)}</span>
            </div>

            <div class="mini-facts">
                <span>Ripiano pronto</span>
                <span>Sportello frontale</span>
            </div>

            <div class="buyer-controls">
                <input
                    class="qty-input"
                    type="number"
                    min="1"
                    max="${quantity}"
                    value="1"
                    id="buyqty-${slotNum}"
                >
                <button class="retro-btn" data-buy="${slotNum}">Compra</button>
            </div>
        </article>
    `;
}

function renderBuyer(machine) {
    if (!machine) return;

    machineName.textContent = machine.name || 'Distributore Vintage';
    const machineItems = getMachineItems(machine);

    itemsGrid.innerHTML = machineItems.map((item, idx) => buyerCardMarkup(item, idx + 1)).join('');
    hydrateImages(itemsGrid);

    itemsGrid.querySelectorAll('[data-buy]').forEach((button) => {
        button.addEventListener('click', async () => {
            const slotNum = Number(button.dataset.buy);
            const machineState = currentMachine();
            const currentItem = getMachineItems(machineState)[slotNum - 1];

            if (!hasStock(currentItem)) {
                showToast('Lo slot non contiene piu prodotti.', 'error');
                renderBuyer(machineState || machine);
                return;
            }

            const quantityInput = document.getElementById(`buyqty-${slotNum}`);
            const quantity = clampNumber(quantityInput && quantityInput.value, 1, Number(currentItem.quantity), 1);

            if (quantityInput) {
                quantityInput.value = String(quantity);
            }

            const response = await resourcePost('buy', {
                machineId: currentMachineId,
                slot: slotNum,
                quantity
            });

            if (!response.success) {
                showToast(response.message || 'Acquisto fallito', 'error');
                return;
            }

            if (response.data && response.data.machine) {
                machines[currentMachineId] = response.data.machine;
                renderBuyer(currentMachine());
            }

            showToast(`Comprato ${response.data.quantity}x ${response.data.label} per ${money(response.data.totalPrice)}`, 'success');
        });
    });
}

// Vendor UI helpers are defined below.

function summaryTileMarkup(label, value, detail) {
    return `
        <div class="summary-tile">
            <span>${esc(label)}</span>
            <strong>${esc(value)}</strong>
            ${detail ? `<small>${esc(detail)}</small>` : ''}
        </div>
    `;
}

function getSlotLimit(machine) {
    return Math.max(1, Number((machine && machine.maxQuantityPerSlot) || 100));
}

function getSlotCount(machine) {
    const machineItems = getMachineItems(machine);
    return Math.max(machineItems.length, Number((machine && machine.maxSlots) || 0));
}

function getVendorInventoryTotals() {
    return vendorInventory.reduce((totals, entry) => {
        totals.types += 1;
        totals.units += Math.max(0, Number(entry.count || 0));
        return totals;
    }, { types: 0, units: 0 });
}

function getMachineStockTotals(machine) {
    return getMachineItems(machine).reduce((totals, item) => {
        if (!hasStock(item)) return totals;

        const quantity = Math.max(0, Number(item.quantity || 0));
        const price = Math.max(0, Number(item.price || 0));
        totals.activeSlots += 1;
        totals.units += quantity;
        totals.value += quantity * price;
        return totals;
    }, { activeSlots: 0, units: 0, value: 0 });
}

function getFreeSlotCount(machine) {
    return getMachineItems(machine).filter((item) => !hasStock(item)).length;
}

function getRemainingCapacity(machine) {
    const slotLimit = getSlotLimit(machine);

    return getMachineItems(machine).reduce((total, item) => {
        if (!hasStock(item)) {
            return total + slotLimit;
        }

        return total + Math.max(0, slotLimit - Number(item.quantity || 0));
    }, 0);
}

function getCompatibleSlots(machine, itemName) {
    const slotLimit = getSlotLimit(machine);

    return getMachineItems(machine).map((slotItem, idx) => {
        const slotNum = idx + 1;
        const occupied = hasStock(slotItem);
        const sameItem = occupied && slotItem.name === itemName;
        const emptySlot = !occupied;

        if (!sameItem && !emptySlot) {
            return null;
        }

        const currentQuantity = sameItem ? Math.max(0, Number(slotItem.quantity || 0)) : 0;
        const capacity = sameItem ? Math.max(0, slotLimit - currentQuantity) : slotLimit;

        if (capacity < 1) {
            return null;
        }

        return {
            slotNum,
            state: sameItem ? 'same' : 'empty',
            item: sameItem ? slotItem : null,
            currentQuantity,
            capacity
        };
    }).filter(Boolean);
}

function getSuggestedSlotNumber(machine, itemName) {
    const compatibleSlots = getCompatibleSlots(machine, itemName);
    const sameSlot = compatibleSlots.find((slot) => slot.state === 'same');
    return (sameSlot || compatibleSlots[0] || {}).slotNum || 0;
}

function getSuggestedPrice(machine, itemName, slotNum) {
    const machineItems = getMachineItems(machine);
    const directSlot = machineItems[slotNum - 1];

    if (hasStock(directSlot) && directSlot.name === itemName) {
        return Math.max(0, Number(directSlot.price || 0));
    }

    const matchingSlot = machineItems.find((item) => hasStock(item) && item.name === itemName);
    return matchingSlot ? Math.max(0, Number(matchingSlot.price || 0)) : 0;
}

function buildCompatibleSlotOptions(machine, itemName, selectedSlot) {
    const compatibleSlots = getCompatibleSlots(machine, itemName);

    if (!compatibleSlots.length) {
        return '<option value="">Nessuno slot disponibile</option>';
    }

    return compatibleSlots.map((slot) => {
        const slotLabel = slot.state === 'same'
            ? `Slot ${slot.slotNum} - ${slot.currentQuantity} presenti`
            : `Slot ${slot.slotNum} - libero`;

        return `<option value="${slot.slotNum}" ${slot.slotNum === selectedSlot ? 'selected' : ''}>${esc(slotLabel)}</option>`;
    }).join('');
}

function inventoryTargetPreviewMarkup(entry, slotInfo, quantity, price) {
    if (!slotInfo) {
        return `
            <div class="vendor-preview-box">
                <div class="vendor-preview-meta">
                    <strong>Nessuno slot compatibile</strong>
                    <small>Libera uno slot o ritira prima uno stock esistente dal distributore.</small>
                </div>
                <p class="notice">Questo oggetto non puo essere aggiunto finche tutti gli slot sono occupati da item diversi o gia pieni.</p>
            </div>
        `;
    }

    const safeQuantity = Math.max(0, Number(quantity || 0));
    const safePrice = Math.max(0, Number(price || 0));
    const resultingQuantity = slotInfo.currentQuantity + safeQuantity;
    const actionLabel = slotInfo.state === 'same' ? 'Aggiorni slot esistente' : 'Occupi slot libero';
    const helperText = slotInfo.state === 'same'
        ? `Slot ${slotInfo.slotNum} contiene gia ${slotInfo.currentQuantity} pezzi. Dopo l aggiunta salira a ${resultingQuantity}.`
        : `Slot ${slotInfo.slotNum} e libero. Dopo l aggiunta conterra ${resultingQuantity} pezzi.`;

    return `
        <div class="vendor-preview-box">
            <div class="vendor-preview-meta">
                <strong>${esc(actionLabel)}</strong>
                <small>${esc(helperText)}</small>
            </div>

            <div class="vendor-card-shell compact">
                <div class="preview-window">
                    ${imageMarkup(entry, 'preview')}
                </div>

                <div class="vendor-copy">
                    <div class="vendor-stats-row">
                        <span class="vendor-pill">Slot ${slotInfo.slotNum}</span>
                        <span class="vendor-pill">${resultingQuantity} pezzi dopo l aggiunta</span>
                    </div>
                    <div class="vendor-stats-row">
                        <span class="vendor-pill">${money(safePrice)} prezzo unitario</span>
                        <span class="vendor-pill">${money(resultingQuantity * safePrice)} valore slot</span>
                    </div>
                    <p>${esc(itemDescription(entry, 'Oggetto stackabile pronto per il caricamento in vetrina.'))}</p>
                </div>
            </div>
        </div>
    `;
}

function inventoryCardMarkup(entry, index, machine) {
    const selectedSlot = getSuggestedSlotNumber(machine, entry.name);
    const defaultPrice = getSuggestedPrice(machine, entry.name, selectedSlot);
    const compatibleSlots = getCompatibleSlots(machine, entry.name);

    return `
        <article class="vendor-side-card" data-inventory-index="${index}">
            <div class="vendor-card-head">
                <div>
                    <strong>${esc(entry.label || entry.name)}</strong>
                    <small>${esc(entry.name)}</small>
                </div>
                <span class="stock-pill">${Number(entry.count || 0)} in inventario</span>
            </div>

            <div class="vendor-card-shell compact">
                <div class="vendor-preview-box">
                    <div class="vendor-preview-meta">
                        <strong>Anteprima articolo</strong>
                        <small>Elemento stackabile pronto al caricamento</small>
                    </div>
                    <div class="preview-window">
                        ${imageMarkup(entry, 'preview')}
                    </div>
                </div>

                <div class="vendor-copy">
                    <p>${esc(itemDescription(entry, 'Questo item non ha una descrizione registrata in ox_inventory.'))}</p>
                    <div class="vendor-stats-row">
                        <span class="vendor-pill">${compatibleSlots.length} slot compatibili</span>
                        <span class="vendor-pill">${money(defaultPrice)} prezzo suggerito</span>
                    </div>

                    <div class="vendor-control-grid">
                        <div class="form-group">
                            <label class="field-label" for="inventory-qty-${index}">Quantita</label>
                            <input type="number" id="inventory-qty-${index}" min="1" value="${compatibleSlots.length ? 1 : 0}">
                        </div>

                        <div class="form-group">
                            <label class="field-label" for="inventory-price-${index}">Prezzo</label>
                            <input type="number" id="inventory-price-${index}" min="0" value="${defaultPrice}">
                        </div>

                        <div class="form-group">
                            <label class="field-label" for="inventory-slot-${index}">Slot</label>
                            <select id="inventory-slot-${index}" ${compatibleSlots.length ? '' : 'disabled'}>
                                ${buildCompatibleSlotOptions(machine, entry.name, selectedSlot)}
                            </select>
                        </div>
                    </div>

                    <div id="inventory-preview-${index}"></div>
                </div>
            </div>

            <div class="vendor-actions-row">
                <button class="retro-btn" id="inventory-add-${index}" ${compatibleSlots.length ? '' : 'disabled'}>Aggiungi al distributore</button>
            </div>

            <small class="notice">Il tasto aggiunge subito i pezzi allo slot scelto, li rimuove dal tuo inventario e aggiorna riepiloghi e vetrina in tempo reale.</small>
        </article>
    `;
}

function stockCardMarkup(item, slotNum, inventoryCount) {
    const quantity = Math.max(0, Number(item.quantity || 0));
    const stockClass = quantity <= 5 ? 'stock-pill low' : 'stock-pill';
    const slotValue = quantity * Math.max(0, Number(item.price || 0));

    return `
        <article class="vendor-side-card" data-stock-slot="${slotNum}">
            <div class="vendor-card-head">
                <div>
                    <strong>${esc(item.label || item.name)}</strong>
                    <small>${esc(item.name)}</small>
                </div>
                <span class="${stockClass}">Slot ${slotNum} • ${quantity} pezzi</span>
            </div>

            <div class="vendor-card-shell">
                <div class="vendor-preview-box">
                    <div class="vendor-preview-meta">
                        <strong>Anteprima vetrina</strong>
                        <small>Ripiano esposto ai clienti</small>
                    </div>
                    <div class="preview-window">
                        ${imageMarkup(item, 'preview')}
                    </div>
                </div>

                <div class="vendor-copy">
                    <p>${esc(itemDescription(item, 'Nessuna descrizione impostata su questo item.'))}</p>

                    <div class="vendor-stats-row">
                        <span class="vendor-pill">${money(item.price)} prezzo unitario</span>
                        <span class="vendor-pill">${money(slotValue)} valore slot</span>
                        <span class="vendor-pill">${inventoryCount} nel tuo inventario</span>
                    </div>

                    <div class="vendor-control-grid">
                        <div class="form-group">
                            <label class="field-label" for="stock-price-${slotNum}">Prezzo</label>
                            <input type="number" id="stock-price-${slotNum}" min="0" value="${Math.max(0, Number(item.price || 0))}">
                        </div>

                        <div class="form-group">
                            <label class="field-label" for="stock-withdraw-${slotNum}">Ritira pezzi</label>
                            <input type="number" id="stock-withdraw-${slotNum}" min="1" max="${quantity}" value="1">
                        </div>

                        <div class="form-group">
                            <label class="field-label">Dopo il ritiro</label>
                            <input type="text" id="stock-after-${slotNum}" value="${Math.max(0, quantity - 1)} pezzi restanti" disabled>
                        </div>
                    </div>
                </div>
            </div>

            <div class="vendor-actions-row">
                <button class="retro-btn alt" id="stock-update-${slotNum}">Aggiorna prezzo</button>
                <button class="retro-btn" id="stock-withdraw-btn-${slotNum}">Ripassa al vendor</button>
            </div>

            <small class="notice">Quando ritiri dallo slot, i pezzi tornano nel tuo inventario e vengono subito esclusi dai conteggi del distributore.</small>
        </article>
    `;
}

function emptyInventoryMarkup() {
    return `
        <div class="vendor-empty-state">
            <div>
                <strong>Inventario vuoto</strong>
                <p>Non hai oggetti stackabili da caricare nel distributore in questo momento.</p>
            </div>
        </div>
    `;
}

function emptyStockMarkup(machine) {
    return `
        <div class="vendor-empty-state">
            <div>
                <strong>Nessun item in vetrina</strong>
                <p>Tutti i ${getSlotCount(machine)} slot sono vuoti. Aggiungi qualcosa dalla colonna di sinistra per iniziare a vendere.</p>
            </div>
        </div>
    `;
}

function renderVendorSummaries(machine) {
    const inventoryTotals = getVendorInventoryTotals();
    const stockTotals = getMachineStockTotals(machine);
    const freeSlots = getFreeSlotCount(machine);
    const slotCount = getSlotCount(machine);
    const remainingCapacity = getRemainingCapacity(machine);

    vendorInventorySummary.innerHTML = [
        summaryTileMarkup('Tipologie in inventario', inventoryTotals.types, 'Solo oggetti stackabili vendibili'),
        summaryTileMarkup('Pezzi disponibili', inventoryTotals.units, 'Pronti da spostare nel distributore'),
        summaryTileMarkup('Slot liberi', `${freeSlots}/${slotCount}`, 'Disponibili per nuovi prodotti'),
        summaryTileMarkup('Capienza residua', remainingCapacity, 'Somma dei pezzi ancora caricabili')
    ].join('');

    vendorStockSummary.innerHTML = [
        summaryTileMarkup('Slot attivi', stockTotals.activeSlots, 'Ripiani con merce esposta'),
        summaryTileMarkup('Pezzi in vetrina', stockTotals.units, 'Conteggio live del distributore'),
        summaryTileMarkup('Valore stock', money(stockTotals.value), 'Quantita x prezzo dei pezzi esposti'),
        summaryTileMarkup('Slot vuoti', slotCount - stockTotals.activeSlots, 'Liberi o appena svuotati')
    ].join('');
}

function bindInventoryCard(index) {
    const entry = vendorInventory[index];
    if (!entry) return;

    const slotSelect = document.getElementById(`inventory-slot-${index}`);
    const quantityInput = document.getElementById(`inventory-qty-${index}`);
    const priceInput = document.getElementById(`inventory-price-${index}`);
    const previewHost = document.getElementById(`inventory-preview-${index}`);
    const addButton = document.getElementById(`inventory-add-${index}`);

    if (!previewHost || !addButton) return;

    const syncCard = (resetPrice = false) => {
        const machine = currentMachine();
        const compatibleSlots = getCompatibleSlots(machine, entry.name);
        let slotInfo = compatibleSlots.find((slot) => slot.slotNum === Number(slotSelect && slotSelect.value));

        if (!slotInfo && compatibleSlots.length && slotSelect) {
            slotInfo = compatibleSlots[0];
            slotSelect.value = String(slotInfo.slotNum);
        }

        const suggestedPrice = slotInfo ? getSuggestedPrice(machine, entry.name, slotInfo.slotNum) : 0;
        if (priceInput && (resetPrice || priceInput.value === '')) {
            priceInput.value = String(suggestedPrice);
        }

        const maxQuantity = Math.min(Math.max(0, Number(entry.count || 0)), slotInfo ? slotInfo.capacity : 0);
        const quantity = quantityInput
            ? clampNumber(quantityInput.value, maxQuantity > 0 ? 1 : 0, Math.max(0, maxQuantity), maxQuantity > 0 ? 1 : 0)
            : 0;
        const price = priceInput ? clampNumber(priceInput.value, 0, Infinity, suggestedPrice) : suggestedPrice;

        if (quantityInput) {
            quantityInput.max = String(Math.max(1, maxQuantity));
            quantityInput.value = String(quantity);
        }

        previewHost.innerHTML = inventoryTargetPreviewMarkup(entry, slotInfo, quantity, price);
        hydrateImages(previewHost);

        addButton.disabled = !slotInfo || maxQuantity < 1 || price < 0;
    };

    if (slotSelect) {
        slotSelect.addEventListener('change', () => syncCard(true));
    }

    if (quantityInput) {
        quantityInput.addEventListener('input', () => syncCard(false));
    }

    if (priceInput) {
        priceInput.addEventListener('input', () => syncCard(false));
    }

    addButton.addEventListener('click', async () => {
        const machine = currentMachine();
        const slotNum = Number(slotSelect && slotSelect.value);
        const slotInfo = getCompatibleSlots(machine, entry.name).find((slot) => slot.slotNum === slotNum);

        if (!slotInfo) {
            showToast('Nessuno slot compatibile disponibile per questo oggetto.', 'error');
            syncCard(false);
            return;
        }

        const quantity = clampNumber(quantityInput && quantityInput.value, 1, Math.min(Number(entry.count || 0), slotInfo.capacity), 1);
        const price = clampNumber(priceInput && priceInput.value, 0, Infinity, getSuggestedPrice(machine, entry.name, slotNum));

        addButton.disabled = true;

        const response = await resourcePost('depositItem', {
            machineId: currentMachineId,
            slot: slotNum,
            payload: {
                name: entry.name,
                quantity,
                price
            }
        });

        if (!response.success) {
            showToast(response.message || 'Errore deposito oggetto', 'error');
            syncCard(false);
            return;
        }

        setVendorState(response.machine, response.inventory);
        renderVendor(currentMachine());
        showToast(`Aggiunti ${response.moved} pezzi allo slot ${slotNum}`, 'success');
    });

    syncCard(true);
}

function bindStockCard(slotNum, item) {
    const updateButton = document.getElementById(`stock-update-${slotNum}`);
    const withdrawButton = document.getElementById(`stock-withdraw-btn-${slotNum}`);
    const withdrawInput = document.getElementById(`stock-withdraw-${slotNum}`);
    const priceInput = document.getElementById(`stock-price-${slotNum}`);
    const afterInput = document.getElementById(`stock-after-${slotNum}`);

    const syncCard = () => {
        const machine = currentMachine();
        const machineItem = getMachineItems(machine)[slotNum - 1] || item;
        const quantity = Math.max(0, Number(machineItem.quantity || 0));
        const withdrawQuantity = withdrawInput
            ? clampNumber(withdrawInput.value, quantity > 0 ? 1 : 0, Math.max(0, quantity), quantity > 0 ? 1 : 0)
            : 0;
        const price = priceInput ? clampNumber(priceInput.value, 0, Infinity, Number(machineItem.price || 0)) : Number(machineItem.price || 0);

        if (withdrawInput) {
            withdrawInput.max = String(Math.max(1, quantity));
            withdrawInput.value = String(withdrawQuantity);
        }

        if (afterInput) {
            afterInput.value = `${Math.max(0, quantity - withdrawQuantity)} pezzi restanti`;
        }

        if (updateButton) {
            updateButton.disabled = price < 0;
        }

        if (withdrawButton) {
            withdrawButton.disabled = withdrawQuantity < 1 || quantity < 1;
        }
    };

    if (withdrawInput) {
        withdrawInput.addEventListener('input', syncCard);
    }

    if (priceInput) {
        priceInput.addEventListener('input', syncCard);
    }

    if (updateButton) {
        updateButton.addEventListener('click', async () => {
            updateButton.disabled = true;

            const response = await resourcePost('saveSlot', {
                machineId: currentMachineId,
                slot: slotNum,
                payload: {
                    price: Number((priceInput && priceInput.value) || 0),
                    label: (item && item.label) || (item && item.name) || ''
                }
            });

            if (!response.success) {
                showToast(response.message || 'Errore aggiornamento prezzo', 'error');
                syncCard();
                return;
            }

            setVendorState(response.machine, response.inventory);
            renderVendor(currentMachine());
            showToast(`Prezzo slot ${slotNum} aggiornato`, 'success');
        });
    }

    if (withdrawButton) {
        withdrawButton.addEventListener('click', async () => {
            const machine = currentMachine();
            const machineItem = getMachineItems(machine)[slotNum - 1] || item;
            const quantity = clampNumber(withdrawInput && withdrawInput.value, 1, Number(machineItem.quantity || 0), 1);

            withdrawButton.disabled = true;

            const response = await resourcePost('withdrawStock', {
                machineId: currentMachineId,
                slot: slotNum,
                quantity
            });

            if (!response.success) {
                showToast(response.message || 'Errore ritiro oggetti', 'error');
                syncCard();
                return;
            }

            setVendorState(response.machine, response.inventory);
            renderVendor(currentMachine());
            showToast(`Ritirati ${response.moved} pezzi dallo slot ${slotNum}`, 'success');
        });
    }

    syncCard();
}

function renderVendor(machine) {
    if (!machine) return;

    vendorMachineName.textContent = `Gestione - ${machine.name || 'Distributore Vintage'}`;
    vendorBalance.textContent = money(machine.balance);

    renderVendorSummaries(machine);

    vendorInventoryList.innerHTML = vendorInventory.length
        ? vendorInventory.map((entry, index) => inventoryCardMarkup(entry, index, machine)).join('')
        : emptyInventoryMarkup();

    const stockedSlots = getMachineItems(machine)
        .map((slotItem, idx) => ({ item: slotItem, slotNum: idx + 1 }))
        .filter(({ item: slotItem }) => hasStock(slotItem));

    vendorStockList.innerHTML = stockedSlots.length
        ? stockedSlots.map(({ item: slotItem, slotNum }) => {
            const inventoryEntry = getInventoryEntry(slotItem.name);
            const inventoryCount = Math.max(0, Number((inventoryEntry && inventoryEntry.count) || 0));
            return stockCardMarkup(slotItem, slotNum, inventoryCount);
        }).join('')
        : emptyStockMarkup(machine);

    vendorStockList.innerHTML = vendorStockList.innerHTML.replaceAll('â€¢', '-');

    hydrateImages(vendorInventoryList);
    hydrateImages(vendorStockList);

    vendorInventory.forEach((_, index) => bindInventoryCard(index));
    stockedSlots.forEach(({ item: slotItem, slotNum }) => bindStockCard(slotNum, slotItem));
}

function setPinValue(value) {
    const maxLength = Number(pinInput.maxLength) > 0 ? Number(pinInput.maxLength) : 10;
    pinInput.value = String(value || '').slice(0, maxLength);
}

function appendPinDigit(digit) {
    if (vendorAuthShell.classList.contains('hidden')) return;
    setPinValue(`${pinInput.value}${digit}`);
}

function clearPinValue() {
    setPinValue('');
}

function backspacePinValue() {
    setPinValue(pinInput.value.slice(0, -1));
}

window.addEventListener('message', (event) => {
    const data = event.data || {};

    if (data.action === 'openBuyer') {
        currentMachineId = data.machine.id;
        machines[currentMachineId] = data.machine;
        vendorAccessUnlocked = false;
        returnVendor.classList.add('hidden');
        activatePanel(buyerUI);
        renderBuyer(data.machine);
        return;
    }

    if (data.action === 'openVendor' || data.action === 'openModeSelect' || data.action === 'openVendorPin') {
        currentMachineId = data.machine.id;
        machines[currentMachineId] = data.machine;
        vendorInventory = [];
        vendorAccessUnlocked = false;
        returnVendor.classList.add('hidden');
        clearPinValue();
        vendorAuthShell.classList.remove('hidden');
        vendorEditorToolbar.classList.add('hidden');
        vendorEditorBody.classList.add('hidden');
        activatePanel(vendorUI);
        return;
    }

    if (data.action === 'syncMachines') {
        machines = data.machines || {};
        const machine = currentMachine();

        if (!machine) return;

        if (!buyerUI.classList.contains('hidden')) {
            renderBuyer(machine);
        }

        if (!vendorUI.classList.contains('hidden')) {
            renderVendor(machine);
        }

        return;
    }

    if (data.action === 'closeAll') {
        vendorAccessUnlocked = false;
        hidePanels();
    }
});

confirmPin.addEventListener('click', async () => {
    const response = await resourcePost('verifyPin', {
        machineId: currentMachineId,
        pin: pinInput.value.trim()
    });

    if (!response.success) {
        showToast(response.message || 'PIN errato', 'error');
        return;
    }

    setVendorState(response.machine, response.inventory);
    vendorAccessUnlocked = true;
    vendorAuthShell.classList.add('hidden');
    vendorEditorToolbar.classList.remove('hidden');
    vendorEditorBody.classList.remove('hidden');
    renderVendor(currentMachine());
    showToast('Accesso proprietario confermato', 'success');
});

document.querySelectorAll('[data-pin-digit]').forEach((button) => {
    button.addEventListener('click', () => appendPinDigit(button.dataset.pinDigit || ''));
});

pinClear.addEventListener('click', clearPinValue);
pinBackspace.addEventListener('click', backspacePinValue);
pinClearBottom.addEventListener('click', clearPinValue);

withdrawBalance.addEventListener('click', async () => {
    const response = await resourcePost('withdrawBalance', { machineId: currentMachineId });

    if (!response.success) {
        showToast(response.message || 'Errore ritiro saldo', 'error');
        return;
    }

    const machine = currentMachine();
    if (machine) {
        machine.balance = 0;
    }

    renderVendor(currentMachine());
    showToast(`Hai ritirato ${money(response.amount)}`, 'success');
});

openBuyerMode.addEventListener('click', () => {
    const machine = currentMachine();
    if (!machine) return;

    buyerUI.classList.remove('hidden');
    vendorUI.classList.add('hidden');
    returnVendor.classList.remove('hidden');
    renderBuyer(machine);
});

returnVendor.addEventListener('click', () => {
    const machine = currentMachine();
    if (!machine) return;

    activatePanel(vendorUI);
    returnVendor.classList.add('hidden');

    if (!vendorAccessUnlocked) {
        vendorAuthShell.classList.remove('hidden');
        vendorEditorToolbar.classList.add('hidden');
        vendorEditorBody.classList.add('hidden');
        return;
    }

    vendorAuthShell.classList.add('hidden');
    vendorEditorToolbar.classList.remove('hidden');
    vendorEditorBody.classList.remove('hidden');
    renderVendor(machine);
});

closeMachine.addEventListener('click', async () => {
    const response = await resourcePost('removeMachine', { machineId: currentMachineId });

    if (!response.success) {
        showToast(response.message || 'Errore chiusura distributore', 'error');
        return;
    }

    vendorAccessUnlocked = false;
    hidePanels();
    showToast(`Distributore chiuso. Ritirati ${money(response.data.money || 0)}`, 'success');
});

document.querySelectorAll('[data-close="true"]').forEach((button) => {
    button.addEventListener('click', () => resourcePost('close'));
});

document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') {
        resourcePost('close');
        return;
    }

    if (vendorAuthShell.classList.contains('hidden')) return;

    if (/^\d$/.test(event.key)) {
        event.preventDefault();
        appendPinDigit(event.key);
        return;
    }

    if (event.key === 'Backspace') {
        event.preventDefault();
        backspacePinValue();
        return;
    }

    if (event.key === 'Delete') {
        event.preventDefault();
        clearPinValue();
        return;
    }

    if (event.key === 'Enter') {
        event.preventDefault();
        confirmPin.click();
    }
});

hidePanels();
resourcePost('requestRefresh').catch(() => {});
