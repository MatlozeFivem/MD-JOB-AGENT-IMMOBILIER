const { createApp } = Vue;

window.onerror = function(msg, url, line, col, error) {
    console.log('NUI ERROR: ' + msg + ' | Line: ' + line);
    return false;
};

// Map label keywords to icons
function getOptionIcon(label) {
    if (!label) return 'fas fa-key';
    const l = label.toLowerCase();
    if (l.includes('penthouse')) return 'fas fa-building';
    if (l.includes('luxe') || l.includes('luxury')) return 'fas fa-gem';
    if (l.includes('villa') || l.includes('maison')) return 'fas fa-house-chimney';
    if (l.includes('moyen') || l.includes('standard')) return 'fas fa-home';
    if (l.includes('campagne') || l.includes('rural')) return 'fas fa-tree';
    if (l.includes('joueur') || l.includes('moi') || l.includes('player')) return 'fas fa-user';
    return 'fas fa-home';
}

// Custom dropdown component
const VSelect = {
    name: 'v-select',
    props: {
        options: { type: Array, default: () => [] },
        modelValue: { default: '' },
        placeholder: { type: String, default: 'Sélectionner...' },
        labelKey: { type: String, default: 'label' },
        valueKey: { type: String, default: 'value' },
    },
    emits: ['update:modelValue'],
    data() { return { open: false }; },
    computed: {
        selectedOption() {
            return this.options.find(o => o[this.valueKey] === this.modelValue) || null;
        }
    },
    methods: {
        toggle() { this.open = !this.open; },
        select(opt) {
            this.$emit('update:modelValue', opt[this.valueKey]);
            this.open = false;
        },
        onOutside(e) {
            if (!this.$el.contains(e.target)) this.open = false;
        },
        getIcon(label) { return getOptionIcon(label); }
    },
    mounted() { document.addEventListener('click', this.onOutside); },
    beforeUnmount() { document.removeEventListener('click', this.onOutside); },
    template: `
        <div class="v-select">
            <div :class="['v-select-trigger', { open }]" @click.stop="toggle">
                <div class="v-select-trigger-inner">
                    <span v-if="selectedOption" class="v-select-icon"><i :class="getIcon(selectedOption[labelKey])"></i></span>
                    <span v-if="selectedOption">{{ selectedOption[labelKey] }}</span>
                    <span v-else class="placeholder">{{ placeholder }}</span>
                </div>
                <i class="fas fa-chevron-down arrow"></i>
            </div>
            <div class="v-select-dropdown" v-if="open">
                <div v-for="opt in options" :key="opt[valueKey]"
                    :class="['v-select-option', { selected: opt[valueKey] === modelValue }]"
                    @click.stop="select(opt)">
                    <div class="v-opt-left">
                        <span class="v-opt-icon"><i :class="getIcon(opt[labelKey])"></i></span>
                        <span class="v-opt-label">{{ opt[labelKey] }}</span>
                    </div>
                    <i class="fas fa-check check"></i>
                </div>
            </div>
        </div>
    `
};

createApp({
    data() {
        return {
            visible: false,
            isCustomer: false,
            playerName: "",
            currentTab: 'properties',
            tabs: [
                { id: 'properties', label: 'Propriétés', icon: 'fas fa-home' },
                { id: 'create', label: 'Créer', icon: 'fas fa-plus' },
                { id: 'management', label: 'Gestion', icon: 'fas fa-chart-line' },
                { id: 'logs', label: 'Historique', icon: 'fas fa-history' },
                { id: 'boss', label: 'Direction', icon: 'fas fa-briefcase', isBoss: true }
            ],
            properties: [],
            logs: [],
            isBoss: false,
            bossData: { money: 0, employees: [] },
            bossAmount: '',
            nearbyPlayers: [],
            interiors: [],
            furnitureTab: 'catalog',
            placedFurniture: [],
            newProperty: {
                name: '',
                price: '',
                interior: '',
                isRental: false
            },
            prepareTarget: {
            property: null,
            price: 0,
            playerId: null
        },
        showPrepareModal: false,
        showSellModal: false,
            sellTarget: {
                property: null,
                playerId: ''
            },
            showKeyModal: false,
            keyTarget: {
                property: null,
                action: '',
                playerId: ''
            },
            showEditModal: false,
            editTarget: {
                propertyId: null,
                name: '',
                price: ''
            },
            keyActionOptions: [
                { label: 'Faire un double de clé', value: 'duplicate' },
                { label: 'Changer la serrure', value: 'changelock' }
            ],
            showVisitModal: false,
            visitTarget: {
                property: null,
                playerId: ''
            },
            showHomeMenu: false,
            homeData: {
                id: null,
                name: '',
                is_rental: false,
                rent_last_paid: null,
                rental_price: 0
            },
            newName: '',
            showRenameModal: false,
            showContractModal: false,
            contractData: {
                propertyName: '',
                price: 0,
                agentName: '',
                propertyId: null,
                agentIdentifier: ''
            },
            showFurnitureModal: false,
            furnitureCatalog: [],
            showRecruitModal: false,
            recruitTarget: {
                playerId: null,
                manualId: ''
            },
            showGradeModal: false,
            gradeTarget: {
                identifier: null,
                name: '',
                newGrade: 0
            },
            isPreparing: false,
            prepareCount: 0
        }
    },
    computed: {
        availableProperties() {
            return this.properties.filter(p => p.for_sale === 1 || p.for_sale === true);
        },
        soldProperties() {
            return this.properties.filter(p => p.for_sale === 0 || p.for_sale === false);
        },
        selectedInterior() {
            if (!this.newProperty.interior) return null;
            const interior = this.interiors.find(i => i.id === this.newProperty.interior);
            if (!interior) return null;

            // Simple relative path (back to basics since dynasty.png works)
            // Added a timestamp to break cache in case FiveM stuck on an old version
            const cacheBuster = Date.now();
            interior.fullImagePath = `${interior.image}?v=${cacheBuster}`;

            return interior;
        }
    },
    mounted() {
        window.addEventListener('message', (event) => {
            const data = event.data;
            
            if (data.type === 'show') {
                this.visible = true;
                this.isCustomer = data.isCustomer || false;
                this.currentTab = this.isCustomer ? 'catalog' : 'properties';
                this.playerName = data.playerName || "";
                this.properties = data.properties || [];
                this.logs = data.logs || [];
                this.nearbyPlayers = data.nearbyPlayers || [];
                this.interiors = data.interiors || [];
                this.isBoss = data.isBoss || false;
                this.bossData = data.bossData || { money: 0, employees: [] };
                
                // CRITICAL: Reset all sub-menus when full menu is opened
                this.showHomeMenu = false;
                this.showFurnitureModal = false;
                this.showRenameModal = false;
                this.showContractModal = false;
            } else if (data.type === 'hide') {
                this.visible = false;
                this.close(); // Use centrally managed close logic
            } else if (data.type === 'showHome') {
                this.visible = true;
                this.showHomeMenu = true;
                this.homeData = data.homeData || {};
                this.furnitureCatalog = data.furnitureCatalog || [];
            } else if (data.type === 'updatePlacedFurniture') {
                this.placedFurniture = data.items || [];
            } else if (data.type === 'openContract') {
                this.contractData = data.data;
                this.showContractModal = true;
                this.visible = true;
            }
        });

        window.addEventListener('keyup', (event) => {
            if (event.key === 'Escape') {
                this.close();
                // Also close sub-modals if any are open
                this.showHomeMenu = false;
                this.showFurnitureModal = false;
                this.showContractModal = false;
                this.showPrepareModal = false;
            }
        });
    },
    methods: {
        depositBoss() {
            if (!this.bossAmount || this.bossAmount <= 0) return;
            fetch(`https://${GetParentResourceName()}/bossAction`, {
                method: 'POST',
                body: JSON.stringify({ action: 'deposit', amount: this.bossAmount })
            });
            this.bossAmount = '';
        },
        withdrawBoss() {
            if (!this.bossAmount || this.bossAmount <= 0) return;
            fetch(`https://${GetParentResourceName()}/bossAction`, {
                method: 'POST',
                body: JSON.stringify({ action: 'withdraw', amount: this.bossAmount })
            });
            this.bossAmount = '';
        },
        formatDate(dateStr) {
            if (!dateStr) return '';
            const d = new Date(dateStr);
            return d.toLocaleDateString('fr-FR') + ' à ' + d.toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' });
        },
        getInteriorIcon(label) {
            return getOptionIcon(label);
        },
        formatPrice(price) {
            if (!price) return '0 $';
            return new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 }).format(price);
        },
        getInteriorLabel(interiorId) {
            const found = this.interiors.find(i => i.id === interiorId);
            return found ? found.label : interiorId;
        },
        getInteriorImage(interiorId) {
            const found = this.interiors.find(i => i.id === interiorId);
            return found ? `${found.image}?v=${Date.now()}` : 'dynasty.png';
        },
        getInteriorDesc(interiorId) {
            const found = this.interiors.find(i => i.id === interiorId);
            return found ? found.description : 'Un logement confortable proposé par notre agence.';
        },
        close() {
            if (!this.visible) return;
            this.visible = false;
            
            // Reset ALL modal states
            this.showHomeMenu = false;
            this.showFurnitureModal = false;
            this.showContractModal = false;
            this.showRenameModal = false;
            this.showVisitModal = false;
            this.showEditModal = false;
            this.showPrepareModal = false;
            this.showSellModal = false;
            this.showKeyModal = false;
            this.showRecruitModal = false;
            this.showGradeModal = false;

            fetch(`https://${GetParentResourceName()}/close`, {
                method: 'POST',
                body: JSON.stringify({})
            });
        },
        createProperty() {
            if (!this.newProperty.name || !this.newProperty.price || !this.newProperty.interior) return;

            fetch(`https://${GetParentResourceName()}/createProperty`, {
                method: 'POST',
                body: JSON.stringify({
                    name: this.newProperty.name,
                    price: parseInt(this.newProperty.price),
                    interior: this.newProperty.interior,
                    is_rental: this.newProperty.isRental
                })
            });

            // Reset form
            this.newProperty = { name: '', price: '', interior: '', isRental: false };
        },
        openSellModal(property) {
            this.sellTarget.property = property;
            this.sellTarget.playerId = '';
            this.showSellModal = true;
        },
        confirmSell() {
            if (!this.sellTarget.playerId || !this.sellTarget.property) return;

            fetch(`https://${GetParentResourceName()}/sellProperty`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.sellTarget.property.id,
                    targetId: parseInt(this.sellTarget.playerId)
                })
            });

            this.showSellModal = false;
            this.close();
        },
        deleteProperty(propertyId) {
            fetch(`https://${GetParentResourceName()}/deleteProperty`, {
                method: 'POST',
                body: JSON.stringify({ propertyId: propertyId })
            });

            // Remove from local list
            this.properties = this.properties.filter(p => p.id !== propertyId);
        },
        openEditModal(property) {
            this.editTarget.propertyId = property.id;
            this.editTarget.name = property.name;
            this.editTarget.price = property.price;
            this.showEditModal = true;
        },
        confirmEdit() {
            if (!this.editTarget.propertyId || !this.editTarget.name || !this.editTarget.price) return;

            fetch(`https://${GetParentResourceName()}/editProperty`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.editTarget.propertyId,
                    name: this.editTarget.name,
                    price: parseInt(this.editTarget.price)
                })
            });

            // Update UI list artificially until refresh
            const prop = this.properties.find(p => p.id === this.editTarget.propertyId);
            if (prop) {
                prop.name = this.editTarget.name;
                prop.price = parseInt(this.editTarget.price);
            }

            this.showEditModal = false;
        },
        openKeyModal(property) {
            this.keyTarget.property = property;
            this.keyTarget.action = '';
            this.keyTarget.playerId = '';
            this.showKeyModal = true;
        },
        confirmKeyAction() {
            if (!this.keyTarget.action || !this.keyTarget.property) return;

            fetch(`https://${GetParentResourceName()}/manageKeys`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.keyTarget.property.id,
                    action: this.keyTarget.action,
                    targetId: this.keyTarget.action === 'duplicate' ? parseInt(this.keyTarget.playerId) : null
                })
            });

            this.showKeyModal = false;
            this.close();
        },
        revokeProperty(propertyId) {
            fetch(`https://${GetParentResourceName()}/revokeProperty`, {
                method: 'POST',
                body: JSON.stringify({ propertyId: propertyId })
            });
            // Update UI list artificially until refresh
            const prop = this.properties.find(p => p.id === propertyId);
            if (prop) {
                prop.for_sale = 1;
                prop.owner = null;
                prop.owner_name = null;
            }
        },
        startVisit(property) {
            this.visitTarget.property = property;
            this.visitTarget.playerId = '';
            this.showVisitModal = true;
        },
        confirmVisit() {
            if (!this.visitTarget.property || !this.visitTarget.playerId) return;
            
            fetch(`https://${GetParentResourceName()}/startAgentVisit`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.visitTarget.property.id,
                    targetId: parseInt(this.visitTarget.playerId)
                })
            });
            this.showVisitModal = false;
            this.close();
        },
        requestClientVisit(property) {
            fetch(`https://${GetParentResourceName()}/startClientVisit`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: property.id
                })
            });
            this.close();
        },
        signContract() {
            if (!this.contractData.propertyId) return;
            fetch(`https://${GetParentResourceName()}/signContract`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.contractData.propertyId,
                    price: this.contractData.price,
                    agentIdentifier: this.contractData.agentIdentifier
                })
            });
            this.showContractModal = false;
            this.close();
        },
        closeContractNui() {
            fetch(`https://${GetParentResourceName()}/closeContract`, {
                method: 'POST',
                body: JSON.stringify({})
            });
            this.showContractModal = false;
            this.close();
        },
        homeAction(action) {
            if (!this.homeData.id) return;

            if (action === 'rename') {
                if (!this.newName) return;
                fetch(`https://${GetParentResourceName()}/homeAction`, {
                    method: 'POST',
                    body: JSON.stringify({ action: 'rename', id: this.homeData.id, newName: this.newName })
                });
                this.showRenameModal = false;
                this.newName = '';
                this.showHomeMenu = false;
            } else {
                fetch(`https://${GetParentResourceName()}/homeAction`, {
                    method: 'POST',
                    body: JSON.stringify({ action: action, id: this.homeData.id })
                });
                this.showHomeMenu = false;
            }
        },
        prepareContract(prop) {
            if (this.isPreparing || this.showPrepareModal) return;
            this.prepareCount++;
            const rid = this.prepareCount;
            console.log(`[md_realestate] [REQ:${rid}] Opening prepare modal for:`, prop.id);
            this.prepareTarget.property = prop;
            this.prepareTarget.price = prop.price;
            this.showPrepareModal = true;
        },
        confirmPrepareContract() {
            if (this.isPreparing || !this.showPrepareModal) return;
            
            const rid = this.prepareCount;
            const prop = this.prepareTarget.property;
            const price = this.prepareTarget.price;
            const targetId = this.prepareTarget.playerId;
            
            if (prop && price && !isNaN(price) && targetId) {
                this.isPreparing = true;
                console.log(`[md_realestate] [REQ:${rid}] Fetching prepareContract with price:`, price, 'for target:', targetId);
                
                fetch(`https://${GetParentResourceName()}/prepareContract`, {
                    method: 'POST',
                    body: JSON.stringify({
                        propertyId: prop.id,
                        price: parseInt(price),
                        targetId: parseInt(targetId),
                        requestId: rid
                    })
                }).then(() => {
                    setTimeout(() => { 
                        this.isPreparing = false; 
                        console.log(`[md_realestate] [REQ:${rid}] Processing finished.`);
                    }, 800);
                }).catch((err) => {
                    console.log(`[md_realestate] [REQ:${rid}] Fetch error:`, err);
                    this.isPreparing = false;
                });
                
                this.showPrepareModal = false;
                this.prepareTarget = { property: null, price: 0, playerId: null };
            }
        },
        selectFurniture(item) {
            this.showFurnitureModal = false;
            this.visible = false;
            fetch(`https://${GetParentResourceName()}/startPlacement`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.homeData.id,
                    model: item.model,
                    price: item.price,
                    label: item.label
                })
            });
        },
        moveFurniture(item) {
            this.showFurnitureModal = false;
            this.visible = false;
            fetch(`https://${GetParentResourceName()}/moveFurniture`, {
                method: 'POST',
                body: JSON.stringify({
                    propertyId: this.homeData.id,
                    id: item.id,
                    model: item.model,
                    label: item.label
                })
            });
        },
        deleteFurniture(item) {
            fetch(`https://${GetParentResourceName()}/deleteFurniture`, {
                method: 'POST',
                body: JSON.stringify({
                    id: item.id
                })
            });
            // Optimistic deletion
            this.placedFurniture = this.placedFurniture.filter(f => f.id !== item.id);
        },
        openRecruitModal() {
            this.recruitTarget.playerId = null;
            this.recruitTarget.manualId = '';
            this.showRecruitModal = true;
        },
        confirmRecruit() {
            const targetId = this.recruitTarget.playerId || parseInt(this.recruitTarget.manualId);
            if (!targetId) return;

            fetch(`https://${GetParentResourceName()}/recruitPlayer`, {
                method: 'POST',
                body: JSON.stringify({
                    targetId: targetId
                })
            });

            this.showRecruitModal = false;
        },
        openGradeModal(emp) {
            this.gradeTarget.identifier = emp.identifier;
            this.gradeTarget.name = emp.name;
            this.gradeTarget.newGrade = emp.grade;
            this.showGradeModal = true;
        },
        confirmGradeChange() {
            if (this.gradeTarget.identifier === null) return;

            fetch(`https://${GetParentResourceName()}/setGrade`, {
                method: 'POST',
                body: JSON.stringify({
                    identifier: this.gradeTarget.identifier,
                    grade: parseInt(this.gradeTarget.newGrade)
                })
            });

            this.showGradeModal = false;
        },
        confirmFire(emp) {
            if (confirm(`Voulez-vous vraiment licencier ${emp.name} ?`)) {
                fetch(`https://${GetParentResourceName()}/fireEmployee`, {
                    method: 'POST',
                    body: JSON.stringify({
                        identifier: emp.identifier
                    })
                });
            }
        }
    }
}).component('v-select', VSelect).mount('#app');
